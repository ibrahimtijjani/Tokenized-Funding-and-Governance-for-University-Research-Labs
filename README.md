# Tokenized Funding and Governance for University Research Labs

A decentralized system built on the Stacks blockchain that enables tokenized funding and governance mechanisms for university research laboratories. This project provides a framework for transparent, community-driven funding allocation and decision-making processes within academic research environments.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
- [Technology Stack](#technology-stack)
- [Project Structure](#project-structure)
- [Getting Started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Installation](#installation)
  - [Development Setup](#development-setup)
- [Smart Contracts](#smart-contracts)
- [Testing](#testing)
- [Deployment](#deployment)
- [Contributing](#contributing)
- [License](#license)

## Overview

This project aims to revolutionize how university research labs are funded and governed by leveraging blockchain technology. By tokenizing research proposals and implementing decentralized governance mechanisms, the system enables:

- Transparent funding allocation processes
- Community-driven decision making
- Automated distribution of funds based on proposal outcomes
- Immutable record of research contributions and funding history

The system is built on the Stacks blockchain, which provides the security of Bitcoin with smart contract capabilities.

## Features

- **Tokenized Funding**: Research proposals are represented as tokens that can be funded by stakeholders
- **Decentralized Governance**: Community voting mechanisms for proposal selection and fund allocation
- **Transparent Tracking**: Immutable records of all funding decisions and research outcomes
- **Automated Distribution**: Smart contracts automatically distribute funds based on predefined criteria
- **Research Lab Management**: Tools for managing lab resources, personnel, and project portfolios
- **Stakeholder Engagement**: Mechanisms for researchers, universities, and community members to participate

## Architecture

The system follows a modular architecture pattern with separation of concerns:

```
┌─────────────────┐    ┌──────────────────┐    ┌──────────────────┐
│   Governance    │    │     Funding      │    │  Research Labs   │
│   Contracts     │    │   Contracts      │    │   Contracts      │
└─────────────────┘    └──────────────────┘    └──────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                    ┌────────────────────┐
                    │  Core Contracts    │
                    └────────────────────┘
                                 │
                    ┌────────────────────┐
                    │     Storage        │
                    └────────────────────┘
```

### Key Components

1. **Governance Contracts**: Handle voting mechanisms, proposal management, and decision-making processes
2. **Funding Contracts**: Manage token creation, fund allocation, and distribution logic
3. **Research Lab Contracts**: Handle lab registration, resource management, and researcher profiles
4. **Storage Contracts**: Provide data persistence for all system state

## Technology Stack

- **Smart Contract Language**: Clarity (Stacks blockchain)
- **Development Framework**: Clarinet
- **Testing Framework**: Vitest with Clarinet SDK
- **Blockchain**: Stacks (Bitcoin layer-2)
- **Token Standards**: SIP-009 (NFT) and SIP-010 (Fungible Token)

## Project Structure

```
.
├── contracts/          # Smart contracts
├── tests/              # Unit and integration tests
├── settings/           # Network configurations
├── rules/              # Project guidelines and standards
├── docs/               # Documentation
├── Clarinet.toml       # Project configuration
├── package.json        # Dependencies and scripts
└── README.md           # This file
```

## Getting Started

### Prerequisites

- Node.js (v18 or higher)
- Clarinet CLI
- Git

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd Tokenized-Funding-and-Governance-for-University-Research-Labs
```

2. Install dependencies:
```bash
npm install
```

### Development Setup

1. Install Clarinet if you haven't already:
```bash
npm install -g @clarinet/cli
```

2. Start the local development environment:
```bash
clarinet devnet start
```

## Smart Contracts

The project follows Clarity best practices and architectural patterns:

- **Modular Design**: Contracts are separated by functionality
- **Access Control**: Role-based permissions for different operations
- **State Management**: Proper use of data variables and maps
- **Error Handling**: Comprehensive error definitions and handling
- **Event Sourcing**: Event-driven architecture for tracking changes

### Contract Guidelines

All contracts follow the standards defined in:
- [Clarity Architecture Patterns](./rules/clarity-architecture-patterns.md)
- [Clarity Best Practices](./rules/clarity-best-practices.md)
- [Clarity Language Rules](./rules/clarity-language-rules.md)
- [Clarity Security Rules](./rules/clarity-security-rules.md)
- [Clarity Testing and Deployment](./rules/clarity-testing-deployment.md)

## Testing

The project uses Vitest with the Clarinet SDK for testing:

```bash
# Run all tests
npm test

# Run tests with coverage report
npm run test:report

# Run tests in watch mode
npm run test:watch
```

### Test Structure

Tests are organized to match the contract structure and follow best practices for:
- Unit testing individual functions
- Integration testing contract interactions
- Property-based testing for edge cases
- Gas usage optimization verification

## Deployment

The project is configured for deployment to Stacks networks:

1. **Development**: Local development with Clarinet
2. **Testing**: Testnet deployment for integration testing
3. **Production**: Mainnet deployment for live usage

Deployment configurations are managed through:
- `Clarinet.toml`: Project-level configuration
- `settings/Devnet.toml`: Development network settings

## Contributing

We welcome contributions to this project! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a pull request

Please ensure your code follows the project's [Clarity Best Practices](./rules/clarity-best-practices.md) and passes all tests.

## License

This project is licensed under the ISC License - see the [LICENSE](LICENSE) file for details.

---

*Built with ❤️ for the Stacks ecosystem and academic research community*