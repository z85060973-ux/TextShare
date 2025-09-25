# TextShare - Token Textbook Sharing Platform

## Overview

TextShare is a decentralized platform for sharing educational resources built on the Stacks blockchain. The platform enables students and educators to share textbooks and educational materials using a token-based system that incentivizes participation and ensures fair access to learning resources.

## Features

### Core Functionality
- **Textbook Registry**: Secure registration and cataloging of educational textbooks
- **Token-Based Sharing**: Users earn tokens for sharing resources and spend tokens to access materials
- **Resource Management**: Track availability, condition, and sharing history of textbooks
- **User Reputation**: Build reputation through successful sharing interactions
- **Access Control**: Ensure only verified users can participate in the sharing economy

### Smart Contracts
1. **Textbook Registry Contract** (`textbook-registry.clar`)
   - Register new textbooks with metadata
   - Track textbook ownership and availability
   - Manage textbook conditions and ratings
   - Handle textbook transfers between users

2. **Token Share Contract** (`token-share.clar`)
   - Manage platform tokens for the sharing economy
   - Handle token rewards for sharing textbooks
   - Process token payments for accessing resources
   - Track user balances and transaction history

## How It Works

1. **Registration**: Users register textbooks they're willing to share, including title, author, condition, and other metadata
2. **Token Rewards**: Users earn tokens when they make their textbooks available for sharing
3. **Resource Access**: Students spend tokens to request access to textbooks from other users
4. **Reputation Building**: Successful sharing interactions build user reputation scores
5. **Community Growth**: The token economy incentivizes more users to contribute resources

## Technical Architecture

- **Blockchain**: Stacks blockchain for secure, decentralized operations
- **Smart Contracts**: Clarity language for robust contract logic
- **Token System**: Native token system for economic incentives
- **Data Storage**: On-chain storage for critical data, off-chain for large metadata

## Getting Started

### Prerequisites
- Clarinet CLI tool
- Node.js and npm
- Stacks wallet for testing

### Installation
1. Clone this repository
2. Install dependencies: `npm install`
3. Check contracts: `clarinet check`
4. Run tests: `npm test`

### Deployment
1. Configure network settings in `settings/` directory
2. Deploy using Clarinet: `clarinet deploy`
3. Test on devnet before mainnet deployment

## Contract Functions

### Textbook Registry
- `register-textbook`: Add a new textbook to the platform
- `update-textbook-status`: Change availability status
- `get-textbook-info`: Retrieve textbook details
- `transfer-textbook-access`: Transfer access rights

### Token Share
- `reward-sharing`: Award tokens for making resources available
- `spend-tokens`: Deduct tokens for accessing resources
- `get-user-balance`: Check token balance
- `transfer-tokens`: Send tokens between users

## Security Features

- Input validation for all contract functions
- Access control for sensitive operations
- Error handling for edge cases
- Protection against common smart contract vulnerabilities

## Contributing

We welcome contributions to improve the TextShare platform. Please follow the contribution guidelines and ensure all tests pass before submitting pull requests.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please open an issue in this repository or contact the development team.

---

*Building a more accessible future for education through blockchain technology* 🗂️
