# ClimatDAO

A decentralized autonomous organization (DAO) built on Stacks blockchain for prioritizing and funding environmental projects through transparent voting, on-chain impact assessment, and automated fund distribution.

## Overview

ClimatDAO enables communities to democratically select and fund climate-focused initiatives. The platform combines stakeholder voting with oracle-based impact verification to ensure accountability and transparency in environmental funding.

## Features

### Democratic Project Governance
- Community members can propose environmental projects with funding requirements
- Transparent voting mechanism with configurable quorum and approval thresholds
- Time-bound voting periods (approximately 10 days per project)
- One vote per address to prevent manipulation

### Transparent Fund Management
- Direct STX contributions to the DAO treasury
- Automated fund allocation to approved projects
- Real-time tracking of allocated, distributed, and remaining funds
- Controlled distribution through contract owner oversight

### Impact Assessment Oracle System
- Authorized oracles verify project completion and impact
- Multiple oracle assessments averaged for objective scoring
- Impact scores range from 0-100 for standardized measurement
- Oracle reputation tracking based on assessment history
- Post-completion verification ensures accountability

### On-Chain Transparency
- All project proposals, votes, and funding publicly recorded
- Immutable audit trail of fund distributions
- Oracle assessments permanently stored on-chain
- Complete project lifecycle tracking from proposal to completion

## Technical Specifications

### Blockchain
- **Platform**: Stacks Blockchain
- **Language**: Clarity (version 3)
- **Epoch**: Latest

### Contract Parameters
- **Voting Period**: 1,440 blocks (~10 days, assuming 10-minute blocks)
- **Quorum Threshold**: 100 votes minimum
- **Approval Threshold**: 60% of votes must be in favor
- **Impact Score Range**: 0-100

### Project Statuses
- `active` - Voting in progress
- `approved` - Passed voting, eligible for funding
- `rejected` - Failed voting requirements
- `completed` - Funded and impact-assessed

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) (Stacks development tool)
- Node.js v16 or higher
- npm or yarn package manager

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ClimatDAO
```

2. Navigate to the contract directory:
```bash
cd ClimatDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Check contract syntax:
```bash
clarinet check
```

5. Run tests:
```bash
npm test
```

## Usage Examples

### Creating a Project Proposal

```clarity
(contract-call? .ClimatDAO create-project
  "Reforestation Initiative"
  u"Plant 10,000 native trees in degraded watershed areas to restore ecosystem health and carbon sequestration capacity."
  u1000000000)  ;; 1,000 STX in microSTX
```

### Voting on a Project

```clarity
;; Vote in favor
(contract-call? .ClimatDAO vote-on-project u1 true)

;; Vote against
(contract-call? .ClimatDAO vote-on-project u1 false)
```

### Contributing Funds to DAO

```clarity
(contract-call? .ClimatDAO contribute-to-dao u500000000)  ;; 500 STX
```

### Finalizing Project Voting

```clarity
(contract-call? .ClimatDAO finalize-project-voting u1)
```

### Checking Project Status

```clarity
(contract-call? .ClimatDAO get-project u1)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-project (project-id uint)`
Returns complete project information including votes, status, and impact score.

**Returns**: `(optional project-data)`

#### `get-vote (project-id uint) (voter principal)`
Retrieves a specific voter's vote on a project.

**Returns**: `(optional {vote: bool})`

#### `get-oracle-info (oracle principal)`
Returns oracle authorization status and assessment statistics.

**Returns**: `(optional oracle-data)`

#### `get-oracle-assessment (project-id uint) (oracle principal)`
Fetches a specific oracle's impact assessment for a project.

**Returns**: `(optional assessment-data)`

#### `get-project-funds (project-id uint)`
Returns funding allocation details for a project.

**Returns**: `(optional {allocated: uint, distributed: uint, remaining: uint})`

#### `get-dao-funds`
Returns total STX balance in DAO treasury.

**Returns**: `(response uint)`

#### `get-project-count`
Returns the total number of projects created.

**Returns**: `(response uint)`

#### `is-oracle (oracle-address principal)`
Checks if an address is an authorized oracle.

**Returns**: `bool`

### Public Functions - Project Management

#### `create-project (title string-ascii) (description string-utf8) (funding-requested uint)`
Creates a new project proposal and initiates voting period.

**Parameters**:
- `title`: Project name (max 100 ASCII characters)
- `description`: Detailed description (max 500 UTF-8 characters)
- `funding-requested`: Amount in microSTX

**Returns**: `(response uint)` - Project ID

**Errors**:
- None (open proposal creation)

#### `vote-on-project (project-id uint) (vote-for bool)`
Casts a vote on an active project proposal.

**Parameters**:
- `project-id`: Target project identifier
- `vote-for`: `true` for approval, `false` for rejection

**Returns**: `(response bool)`

**Errors**:
- `err-not-found` (u101): Project doesn't exist
- `err-already-voted` (u102): Sender already voted
- `err-voting-closed` (u103): Voting period ended

#### `finalize-project-voting (project-id uint)`
Concludes voting and determines project approval status.

**Parameters**:
- `project-id`: Project to finalize

**Returns**: `(response {approved: bool, status: string-ascii})`

**Errors**:
- `err-not-found` (u101): Project doesn't exist
- `err-voting-closed` (u103): Voting period not yet ended
- `err-project-not-active` (u110): Project already finalized

### Public Functions - Fund Management

#### `contribute-to-dao (amount uint)`
Transfers STX to DAO treasury for project funding.

**Parameters**:
- `amount`: STX amount in microSTX

**Returns**: `(response bool)`

**Errors**:
- Standard STX transfer errors (insufficient balance, etc.)

#### `distribute-funds (project-id uint) (amount uint)`
Distributes allocated funds to approved project proposer (owner-only).

**Parameters**:
- `project-id`: Target approved project
- `amount`: STX to distribute in microSTX

**Returns**: `(response bool)`

**Errors**:
- `err-owner-only` (u100): Only contract owner can execute
- `err-not-found` (u101): Project doesn't exist
- `err-project-not-approved` (u106): Project not approved
- `err-insufficient-funds` (u105): Exceeds available funds

### Public Functions - Oracle Management

#### `add-oracle (oracle-address principal)`
Authorizes a new impact assessment oracle (owner-only).

**Parameters**:
- `oracle-address`: Principal to authorize

**Returns**: `(response bool)`

**Errors**:
- `err-owner-only` (u100): Only contract owner can execute
- `err-already-oracle` (u107): Address already authorized

#### `remove-oracle (oracle-address principal)`
Revokes oracle authorization (owner-only).

**Parameters**:
- `oracle-address`: Oracle to deauthorize

**Returns**: `(response bool)`

**Errors**:
- `err-owner-only` (u100): Only contract owner can execute

#### `submit-impact-assessment (project-id uint) (impact-score uint)`
Submits verified impact assessment for completed project (oracle-only).

**Parameters**:
- `project-id`: Completed project to assess
- `impact-score`: Impact rating (0-100)

**Returns**: `(response bool)`

**Errors**:
- `err-not-found` (u101): Project doesn't exist
- `err-unauthorized` (u104): Sender not authorized oracle
- `err-funds-already-distributed` (u109): Project funds not distributed
- `err-invalid-impact-score` (u108): Score exceeds 100
- `err-already-voted` (u102): Oracle already assessed this project

### Admin Functions

#### `update-project-status (project-id uint) (new-status string-ascii)`
Manually updates project status (owner-only).

**Parameters**:
- `project-id`: Project to update
- `new-status`: New status string

**Returns**: `(response bool)`

**Errors**:
- `err-owner-only` (u100): Only contract owner can execute
- `err-not-found` (u101): Project doesn't exist

## Deployment Guide

### Local Development Deployment

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
(contract-call? .ClimatDAO ...)
```

### Testnet Deployment

1. Configure deployment in `Clarinet.toml`

2. Generate deployment plan:
```bash
clarinet deployment generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployment apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Audit contract code thoroughly

2. Generate mainnet deployment plan:
```bash
clarinet deployment generate --mainnet
```

3. Review deployment configuration

4. Deploy to mainnet:
```bash
clarinet deployment apply -p deployments/default.mainnet-plan.yaml
```

## Security Considerations

### Access Control
- Contract owner has elevated privileges (fund distribution, oracle management, status updates)
- Oracle authorization restricted to contract owner
- No transfer of ownership mechanism implemented

### Voting Integrity
- One vote per address enforcement prevents duplicate voting
- Time-locked voting periods prevent manipulation
- Votes are immutable once cast

### Fund Safety
- Funds held in contract-controlled address
- Distribution requires explicit owner action
- Amount validations prevent over-distribution
- Treasury balance tracked separately from allocations

### Oracle Trust Model
- Multiple oracle assessments averaged to reduce bias
- Oracle reputation tracking enables accountability
- Impact assessments only accepted after fund distribution
- Assessments are immutable once submitted

### Known Limitations
- Contract owner is centralized point of control
- No dispute resolution mechanism for impact assessments
- No proposal modification after creation
- No vote delegation or proxy voting
- Fixed voting parameters (cannot be changed without redeployment)

### Best Practices
- Thoroughly vet oracle candidates before authorization
- Maintain diverse oracle pool to prevent collusion
- Regularly monitor treasury balance and allocations
- Document project requirements clearly in proposals
- Verify project completion before distributing full funding
- Consider gradual fund distribution based on milestones

## Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage and cost analysis:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Project Structure

```
ClimatDAO/
├── ClimatDAO_contract/
│   ├── contracts/
│   │   └── ClimatDAO.clar       # Main contract
│   ├── tests/                    # Test files
│   ├── settings/                 # Clarinet configuration
│   ├── Clarinet.toml            # Project manifest
│   ├── package.json             # Node dependencies
│   └── vitest.config.js         # Test configuration
└── README.md                     # This file
```

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Project or resource not found |
| u102 | err-already-voted | Duplicate vote attempt |
| u103 | err-voting-closed | Voting period ended or not yet ended |
| u104 | err-unauthorized | Unauthorized oracle action |
| u105 | err-insufficient-funds | Insufficient DAO treasury balance |
| u106 | err-project-not-approved | Project not in approved status |
| u107 | err-already-oracle | Address already authorized as oracle |
| u108 | err-invalid-impact-score | Impact score exceeds maximum (100) |
| u109 | err-funds-already-distributed | Funds not yet distributed or already assessed |
| u110 | err-project-not-active | Project not in active status |

## Contributing

Contributions are welcome. Please ensure:
- All tests pass before submitting pull requests
- New features include corresponding tests
- Code follows Clarity best practices
- Documentation updated for new functionality

## License

ISC

## Version

1.0.0

## Support

For issues, questions, or contributions, please open an issue in the project repository.
