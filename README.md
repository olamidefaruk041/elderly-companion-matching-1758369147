# Elderly Companion Matching System

## Overview

The Elderly Companion Matching System is a decentralized platform designed to safely connect elderly individuals with volunteer companions while providing non-intrusive wellness monitoring capabilities. This blockchain-based solution ensures transparency, safety, and accountability in intergenerational companionship programs.

## Project Description

Intergenerational companionship program with safety features that facilitates meaningful connections between seniors and volunteers while maintaining comprehensive wellness monitoring and safety protocols.

## Core Features

### 1. Safe Companion Matching
- Secure matching algorithm between elderly users and volunteer companions
- Background verification and approval processes
- Rating and feedback system for ongoing safety assessment
- Emergency contact management and notification system

### 2. Wellness Monitoring
- Non-intrusive wellness check-ins and monitoring
- Automated alerts for missed check-ins or concerning patterns
- Health status tracking with privacy protection
- Emergency response coordination

## Smart Contracts

### companion-matching.clar
Handles the core functionality for matching elderly individuals with suitable companion volunteers, including:
- User registration and profile management
- Matching algorithm implementation
- Safety verification processes
- Relationship management and tracking

### wellness-monitoring.clar
Manages wellness tracking and monitoring features:
- Regular wellness check-ins
- Health status updates
- Alert system for emergency situations
- Privacy-protected health data management

## Technology Stack

- **Blockchain**: Stacks (Clarity smart contracts)
- **Development Framework**: Clarinet
- **Language**: Clarity

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation

1. Clone the repository:
```bash
git clone https://github.com/chineduofor/elderly-companion-matching.git
cd elderly-companion-matching
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage

### Deploying Contracts

1. Configure your deployment settings in `Clarinet.toml`
2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

### Testing

Run the test suite:
```bash
clarinet test
```

## Safety Features

- **Identity Verification**: Multi-step verification process for all participants
- **Background Checks**: Integration with verification services
- **Emergency Protocols**: Immediate alert systems for emergency situations
- **Privacy Protection**: Zero-knowledge proofs for sensitive health information
- **Consent Management**: Granular consent controls for data sharing

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

Project Link: [https://github.com/chineduofor/elderly-companion-matching](https://github.com/chineduofor/elderly-companion-matching)

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Clarity language documentation and community
- Healthcare professionals who provided input on wellness monitoring protocols