// package.json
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
    "joi": "^17.11.0"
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

// server.js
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