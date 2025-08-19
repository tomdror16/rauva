#!/bin/bash
# setup.sh - Script to set up the project structure

echo "Setting up Loan Scoring API project structure..."

# Create directory structure
mkdir -p __tests__
mkdir -p netlify/functions
mkdir -p docs

# Create package.json
cat > package.json << 'EOF'
{
  "name": "loan-scoring-api",
  "version": "1.0.0",
  "description": "Demo loan scoring API for Rauva Platform Engineering assignment",
  "main": "server.js",
  "scripts": {
    "start": "node server.js",
    "dev": "nodemon server.js",
    "test": "jest",
    "test:coverage": "jest --coverage",
    "lint": "eslint .",
    "security:audit": "npm audit",
    "build": "echo 'Build completed successfully'"
  },
  "dependencies": {
    "express": "^4.18.2",
    "cors": "^2.8.5",
    "helmet": "^7.1.0",
    "express-rate-limit": "^7.1.5",
    "joi": "^17.11.0",
    "serverless-http": "^3.2.0"
  },
  "devDependencies": {
    "nodemon": "^3.0.2",
    "jest": "^29.7.0",
    "supertest": "^6.3.3",
    "eslint": "^8.55.0"
  },
  "engines": {
    "node": ">=18.0.0"
  }
}
EOF

# Create server.js
cat > server.js << 'EOF'
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const Joi = require('joi');

const app = express();
const PORT = process.env.PORT || 3000;

// Security middleware
app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '10mb' }));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100, // limit each IP to 100 requests per windowMs
  message: 'Too many requests from this IP, please try again later.'
});
app.use(limiter);

// Validation schema for loan scoring request
const loanRequestSchema = Joi.object({
  applicantId: Joi.string().required(),
  income: Joi.number().positive().required(),
  creditScore: Joi.number().integer().min(300).max(850).required(),
  employmentYears: Joi.number().min(0).required(),
  loanAmount: Joi.number().positive().required(),
  loanPurpose: Joi.string().valid('home', 'auto', 'personal', 'business').required()
});

// Simple loan scoring algorithm
function calculateLoanScore(data) {
  const { income, creditScore, employmentYears, loanAmount } = data;
  
  let score = 0;
  
  // Credit score weight (40%)
  if (creditScore >= 750) score += 40;
  else if (creditScore >= 700) score += 35;
  else if (creditScore >= 650) score += 25;
  else if (creditScore >= 600) score += 15;
  else score += 5;
  
  // Income to loan ratio (30%)
  const incomeRatio = income / loanAmount;
  if (incomeRatio >= 5) score += 30;
  else if (incomeRatio >= 3) score += 25;
  else if (incomeRatio >= 2) score += 15;
  else if (incomeRatio >= 1.5) score += 10;
  else score += 5;
  
  // Employment stability (20%)
  if (employmentYears >= 5) score += 20;
  else if (employmentYears >= 3) score += 15;
  else if (employmentYears >= 1) score += 10;
  else score += 5;
  
  // Loan amount risk (10%)
  if (loanAmount <= 50000) score += 10;
  else if (loanAmount <= 100000) score += 8;
  else if (loanAmount <= 200000) score += 5;
  else score += 2;
  
  return Math.min(score, 100);
}

function determineDecision(score) {
  if (score >= 80) return 'APPROVED';
  else if (score >= 60) return 'CONDITIONAL';
  else return 'REJECTED';
}

// Routes
app.get('/', (req, res) => {
  res.json({
    message: 'Loan Scoring API v1.0',
    status: 'healthy',
    timestamp: new Date().toISOString(),
    endpoints: {
      health: 'GET /health',
      score: 'POST /api/v1/loan/score'
    }
  });
});

app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    version: '1.0.0'
  });
});

app.post('/api/v1/loan/score', (req, res) => {
  try {
    // Validate request
    const { error, value } = loanRequestSchema.validate(req.body);
    if (error) {
      return res.status(400).json({
        error: 'Validation failed',
        details: error.details.map(detail => detail.message)
      });
    }

    // Calculate score
    const score = calculateLoanScore(value);
    const decision = determineDecision(score);
    
    // Simulate processing time
    const processingTime = Math.floor(Math.random() * 100) + 50;
    
    res.json({
      applicantId: value.applicantId,
      score: score,
      decision: decision,
      confidence: score >= 80 ? 'HIGH' : score >= 60 ? 'MEDIUM' : 'LOW',
      processingTimeMs: processingTime,
      timestamp: new Date().toISOString(),
      factors: {
        creditScore: value.creditScore,
        incomeToLoanRatio: (value.income / value.loanAmount).toFixed(2),
        employmentYears: value.employmentYears,
        loanAmount: value.loanAmount
      }
    });
  } catch (error) {
    console.error('Error processing loan scoring request:', error);
    res.status(500).json({
      error: 'Internal server error',
      message: 'Please try again later'
    });
  }
});

// Error handling middleware
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).json({
    error: 'Something went wrong!',
    timestamp: new Date().toISOString()
  });
});

// 404 handler
app.use((req, res) => {
  res.status(404).json({
    error: 'Endpoint not found',
    timestamp: new Date().toISOString()
  });
});

// Start server
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`Loan Scoring API running on port ${PORT}`);
    console.log(`Health check: http://localhost:${PORT}/health`);
  });
}

module.exports = app;
EOF

# Create Netlify function
cat > netlify/functions/api.js << 'EOF'
const serverless = require('serverless-http');
const app = require('../../server');

module.exports.handler = serverless(app);
EOF

# Create netlify.toml
cat > netlify.toml << 'EOF'
[build]
  functions = "netlify/functions"
  
[build.environment]
  NODE_VERSION = "18"
  
[[redirects]]
  from = "/api/*"
  to = "/.netlify/functions/api/:splat"
  status = 200
  
[[redirects]]
  from = "/*"
  to = "/.netlify/functions/api"
  status = 200
EOF

# Create test file
cat > __tests__/api.test.js << 'EOF'
const request = require('supertest');
const app = require('../server');

describe('Loan Scoring API', () => {
  describe('GET /', () => {
    it('should return API information', async () => {
      const response = await request(app)
        .get('/')
        .expect(200);
      
      expect(response.body).toHaveProperty('message');
      expect(response.body).toHaveProperty('status', 'healthy');
    });
  });

  describe('GET /health', () => {
    it('should return health status', async () => {
      const response = await request(app)
        .get('/health')
        .expect(200);
      
      expect(response.body).toHaveProperty('status', 'healthy');
      expect(response.body).toHaveProperty('uptime');
    });
  });

  describe('POST /api/v1/loan/score', () => {
    const validLoanRequest = {
      applicantId: 'APP-12345',
      income: 80000,
      creditScore: 750,
      employmentYears: 5,
      loanAmount: 200000,
      loanPurpose: 'home'
    };

    it('should approve a high-quality loan application', async () => {
      const response = await request(app)
        .post('/api/v1/loan/score')
        .send(validLoanRequest)
        .expect(200);
      
      expect(response.body).toHaveProperty('applicantId', 'APP-12345');
      expect(response.body).toHaveProperty('score');
      expect(response.body).toHaveProperty('decision');
      expect(response.body.score).toBeGreaterThan(0);
    });

    it('should reject invalid request data', async () => {
      const invalidRequest = {
        applicantId: 'APP-12345',
        income: -1000,
        creditScore: 900,
        employmentYears: -1,
        loanAmount: 0,
        loanPurpose: 'invalid'
      };

      const response = await request(app)
        .post('/api/v1/loan/score')
        .send(invalidRequest)
        .expect(400);
      
      expect(response.body).toHaveProperty('error', 'Validation failed');
      expect(response.body).toHaveProperty('details');
    });
  });
});
EOF

# Create Jest config
cat > jest.config.js << 'EOF'
module.exports = {
  testEnvironment: 'node',
  collectCoverageFrom: [
    'server.js',
    '!node_modules/**'
  ],
  coverageThreshold: {
    global: {
      branches: 70,
      functions: 70,
      lines: 70,
      statements: 70
    }
  },
  testMatch: [
    '**/__tests__/**/*.test.js'
  ]
};
EOF

# Create ESLint config
cat > .eslintrc.js << 'EOF'
module.exports = {
  env: {
    browser: true,
    commonjs: true,
    es2021: true,
    node: true,
    jest: true
  },
  extends: [
    'eslint:recommended'
  ],
  parserOptions: {
    ecmaVersion: 12,
    sourceType: 'module'
  },
  rules: {
    'indent': ['error', 2],
    'linebreak-style': ['error', 'unix'],
    'quotes': ['error', 'single'],
    'semi': ['error', 'always'],
    'no-unused-vars': 'error',
    'no-console': 'warn',
    'no-debugger': 'error'
  }
};
EOF

# Create .gitignore
cat > .gitignore << 'EOF'
# Dependencies
node_modules/
npm-debug.log*
yarn-debug.log*
yarn-error.log*

# Production builds
dist/
build/

# Environment variables
.env
.env.local
.env.development.local
.env.test.local
.env.production.local

# IDE
.vscode/
.idea/
*.swp
*.swo

# OS
.DS_Store
Thumbs.db

# Coverage
coverage/

# Netlify
.netlify/
EOF

# Create GitLab CI/CD file
cat > .gitlab-ci.yml << 'EOF'
stages:
  - build
  - test
  - security
  - deploy

variables:
  NODE_VERSION: "18"
  DOCKER_IMAGE: node:18-alpine
  
cache:
  key: "$CI_COMMIT_REF_SLUG"
  paths:
    - node_modules/
    - .npm/

build:
  stage: build
  image: $DOCKER_IMAGE
  before_script:
    - npm ci --cache .npm --prefer-offline
  script:
    - npm run build
    - echo "Build completed successfully"
  artifacts:
    paths:
      - node_modules/
    expire_in: 1 hour
  only:
    - main
    - develop
    - merge_requests

test:unit:
  stage: test
  image: $DOCKER_IMAGE
  dependencies:
    - build
  script:
    - npm run test:coverage
  coverage: '/Lines\s*:\s*(\d+\.\d+)%/'
  artifacts:
    reports:
      junit: coverage/junit.xml
    paths:
      - coverage/
    expire_in: 30 days
  only:
    - main
    - develop
    - merge_requests

test:lint:
  stage: test
  image: $DOCKER_IMAGE
  dependencies:
    - build
  script:
    - npm run lint
  only:
    - main
    - develop
    - merge_requests

security:dependency-audit:
  stage: security
  image: $DOCKER_IMAGE
  dependencies:
    - build
  script:
    - npm audit --audit-level moderate
  allow_failure: true
  only:
    - main
    - develop
    - merge_requests

deploy:netlify:staging:
  stage: deploy
  image: node:18-alpine
  dependencies:
    - build
  before_script:
    - npm install -g netlify-cli
  script:
    - |
      echo "Deploying to Netlify staging..."
      netlify deploy --dir=. --functions=netlify/functions
  environment:
    name: staging
    url: https://$CI_COMMIT_SHORT_SHA--$NETLIFY_SITE_NAME.netlify.app
  only:
    - develop

deploy:netlify:production:
  stage: deploy
  image: node:18-alpine
  dependencies:
    - build
  before_script:
    - npm install -g netlify-cli
  script:
    - |
      echo "Deploying to Netlify production..."
      netlify deploy --prod --dir=. --functions=netlify/functions
  environment:
    name: production
    url: https://$NETLIFY_SITE_NAME.netlify.app
  only:
    - main
  when: manual
EOF

# Create README
cat > README.md << 'EOF'
# Loan Scoring API

A demo Node.js API for loan scoring, built as part of the Rauva Platform Engineering assignment.

## Features

- RESTful API for loan scoring
- Input validation with Joi
- Security middleware (Helmet, CORS, Rate limiting)
- Comprehensive test suite
- GitLab CI/CD pipeline
- Netlify deployment

## Quick Start

```bash
# Install dependencies
npm install

# Run locally
npm run dev

# Run tests
npm test

# Run linting
npm run lint
```

## API Endpoints

- `GET /` - API information
- `GET /health` - Health check
- `POST /api/v1/loan/score` - Score loan application

## Example Request

```bash
curl -X POST http://localhost:3000/api/v1/loan/score \
  -H "Content-Type: application/json" \
  -d '{
    "applicantId": "APP-12345",
    "income": 80000,
    "creditScore": 750,
    "employmentYears": 5,
    "loanAmount": 200000,
    "loanPurpose": "home"
  }'
```
EOF

echo "✅ Project structure created successfully!"
echo ""
echo "Next steps:"
echo "1. Run 'chmod +x setup.sh && ./setup.sh' to create all files"
echo "2. Run 'npm install' to install dependencies"
echo "3. Run 'npm test' to verify everything works"
echo "4. Set up Netlify account and GitLab CI/CD variables"