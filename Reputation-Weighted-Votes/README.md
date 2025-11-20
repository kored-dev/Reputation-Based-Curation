# Decentralized Content Quality Assessment Platform

A community-driven platform for collaborative content evaluation featuring weighted voting mechanisms, dynamic reputation scoring, curator governance, and automated reward distribution based on content quality metrics.

## Overview

This Clarity smart contract implements a decentralized content evaluation system where community members can submit content, vote on submissions, and earn rewards based on their contributions. The platform uses a reputation-based system to weight votes and ensure high-quality content curation.

## Key Features

### Content Submission System
- Submit content with title, description, content hash, category, and tags
- Submission fee of 1 STX per submission
- Automated evaluation window of 144 blocks
- Support for multiple content categories with weighted scoring

### Reputation-Based Voting
- Weighted voting power based on participant reputation
- Reputation tiers determine voting influence (1x, 3x, 5x, 10x)
- Dynamic reputation adjustment based on platform activity
- Protection against duplicate voting

### Curator Governance
- Curator assignment for content oversight
- Minimum reputation threshold of 10 required for curator status
- Curators can flag inappropriate content
- Curator workload tracking (max 50 assignments per curator)

### Automated Reward Distribution
- Quality score calculation based on votes and category weights
- Reward allocation: 60% to authors, 20% to curators, 20% to voters
- Reputation bonuses for approved content
- Automated token balance management

### Content Categories
Pre-configured categories with individual weight multipliers:
- Technology (100x)
- Science (100x)
- Education (100x)
- Health (95x)
- News (90x)
- Business (85x)
- Art (80x)
- Politics (75x)
- Sports (70x)
- Entertainment (60x)

## Contract Architecture

### Data Structures

**Content Submissions**
- Unique submission ID
- Creator principal
- Title (max 100 characters)
- Description (max 500 characters)
- Content hash (40-64 characters)
- Category classification
- Submission and evaluation deadline blocks
- Current state (under evaluation, approved, rejected, flagged)
- Vote weights (positive and negative)
- Allocated rewards
- Assigned curator

**Participant Reputation**
- Score range: 0-10,000
- Dynamic adjustment based on actions
- Determines voting power and curator eligibility

**Evaluation Votes**
- Submission ID and voter mapping
- Vote direction (positive/negative)
- Vote weight
- Block height timestamp

### State Constants

**Submission States**
- 0: Under Evaluation
- 1: Community Approved
- 2: Community Rejected
- 3: Flagged as Inappropriate

**Configuration Parameters**
- Evaluation window: 144 blocks
- Minimum curator reputation: 10
- Submission fee: 1,000,000 microSTX (1 STX)
- Maximum category weight: 1,000
- Maximum reputation score: 10,000

## Public Functions

### Content Management

**create-content-submission**
```clarity
(create-content-submission 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (content-hash (string-ascii 64))
    (category (string-ascii 50))
    (tags (list 10 (string-ascii 20))))
```
Submit new content for community evaluation. Requires 1 STX submission fee.

**report-inappropriate-content**
```clarity
(report-inappropriate-content 
    (submission-id uint) 
    (violation-reason (string-ascii 200)))
```
Flag content as inappropriate. Requires curator status or administrator privileges.

### Voting System

**cast-evaluation-vote**
```clarity
(cast-evaluation-vote 
    (submission-id uint) 
    (vote-positive bool))
```
Cast a weighted vote on content submission. Vote weight determined by caller's reputation.

**conclude-submission-evaluation**
```clarity
(conclude-submission-evaluation (submission-id uint))
```
Finalize evaluation after deadline passes. Determines approval/rejection and distributes rewards.

### Curator Functions

**designate-submission-curator**
```clarity
(designate-submission-curator 
    (submission-id uint) 
    (curator-address principal))
```
Assign a curator to oversee content evaluation. Requires curator eligibility.

### User Functions

**configure-feed-preferences**
```clarity
(configure-feed-preferences 
    (categories (list 10 (string-ascii 50)))
    (min-reputation uint))
```
Set personalized content feed preferences.

**withdraw-earned-tokens**
```clarity
(withdraw-earned-tokens (withdrawal-amount uint))
```
Withdraw accumulated STX rewards from token balance.

### Administrative Functions

**modify-category-weighting**
```clarity
(modify-category-weighting 
    (category (string-ascii 50)) 
    (weight uint))
```
Adjust the quality score multiplier for a category. Administrator only.

**adjust-platform-fee-rate**
```clarity
(adjust-platform-fee-rate (new-fee-percentage uint))
```
Modify platform fee percentage (max 50%). Administrator only.

**register-new-category**
```clarity
(register-new-category (category (string-ascii 50)))
```
Add a new content category to the platform. Administrator only.

## Read-Only Functions

### Query Functions

- `fetch-submission-details`: Get complete submission information
- `query-participant-reputation`: Check reputation score for any principal
- `query-token-balance`: View accumulated token balance
- `fetch-vote-record`: Retrieve vote details for specific submission/voter
- `fetch-submission-tags`: Get metadata tags for submission
- `query-category-weight`: View multiplier for specific category
- `fetch-feed-preferences`: Get user's feed configuration
- `query-curator-assignments`: List all submissions assigned to curator
- `calculate-content-quality-score`: Compute quality score for submission
- `get-latest-submission-id`: Get current submission counter
- `get-total-reward-pool`: View accumulated reward treasury
- `get-approved-category-list`: List all valid categories
- `verify-voting-eligibility`: Check if participant can vote on submission
- `check-submission-state`: Verify if submission is in specific state

## Reputation System

### Earning Reputation
- Submit content: +1 reputation
- Cast vote: +1 reputation
- Content approved: +10 reputation (author), +5 reputation (curator)

### Losing Reputation
- Content flagged as inappropriate: -5 reputation

### Voting Power Tiers
- Reputation < 20: 1x voting power
- Reputation 20-49: 3x voting power
- Reputation 50-99: 5x voting power
- Reputation >= 100: 10x voting power

## Reward Distribution

When content is approved, rewards are calculated based on:
1. Net positive votes (positive minus negative)
2. Category weight multiplier
3. Base reward of 1,000 microSTX per quality point

Distribution breakdown:
- 60% to content creator
- 20% to assigned curator
- 20% to voter pool

## Error Codes

- 400: Invalid parameter
- 401: Unauthorized access
- 402: Insufficient funds
- 403: Curator requirements not met
- 404: Resource not found
- 409: Duplicate vote attempt
- 410: Resource already exists
- 411: Evaluation window closed
- 412: Submission not active
- 413: Malformed input
- 414: Empty string provided
- 415: Unrecognized category

## Input Validation

The contract implements comprehensive validation for all inputs:
- Title: 1-100 characters
- Description: 1-500 characters
- Content hash: 40-64 characters
- Tags: Maximum 10 tags, each 1-20 characters
- Categories: Must exist in approved list
- Amounts: Positive values up to 1,000,000,000,000
- Weights: Maximum 1,000
- Reputation: Maximum 10,000