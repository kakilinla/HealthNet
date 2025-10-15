# HealthNet - Smart Health Data Sharing System 🏥

A secure, blockchain-based system for patient-to-doctor health data transfer using Clarity smart contracts on the Stacks blockchain.

## Overview

HealthNet provides a decentralized solution for managing and sharing health records securely between patients and healthcare providers. The system ensures data privacy, integrity, and controlled access through smart contracts.

## Features

### Patient Records Management
- **Secure Data Storage**: Patient health records stored on-chain with encryption
- **Patient Control**: Patients maintain full ownership and control of their health data
- **Immutable History**: All medical records are permanently recorded with timestamps
- **Privacy Protection**: Sensitive data is properly managed with access controls

### Doctor Access Control
- **Permission Management**: Doctors must request and be granted access to patient records
- **Time-Limited Access**: Access permissions can be set with expiration dates
- **Audit Trail**: All access attempts and approvals are logged
- **Revocable Permissions**: Patients can revoke doctor access at any time

## Smart Contracts

### 1. Patient Records Contract (`patient-records.clar`)
Manages the core health data storage and patient operations:

- **Record Creation**: Patients can create and update their health records
- **Data Retrieval**: Authorized retrieval of patient health information
- **Record Versioning**: Maintain history of medical record updates
- **Emergency Access**: Special provisions for emergency medical situations

### 2. Doctor Access Contract (`doctor-access.clar`)
Handles doctor authentication and access permission management:

- **Doctor Registration**: Healthcare providers register their credentials
- **Access Requests**: Doctors request permission to view specific patient records
- **Permission Granting**: Patients approve or deny access requests
- **Access Monitoring**: Track and log all access activities

## Data Structure

### Patient Record
```
{
  patient-id: principal,
  medical-history: string,
  current-medications: string,
  allergies: string,
  emergency-contact: string,
  last-updated: uint,
  record-hash: string
}
```

### Doctor Access Permission
```
{
  doctor-id: principal,
  patient-id: principal,
  access-level: string,
  granted-at: uint,
  expires-at: uint,
  status: string
}
```

## Security Features

- **Principal-based Authentication**: Uses Stacks blockchain principals for identity
- **Permission-based Access Control**: Multi-level access permissions
- **Data Integrity**: Cryptographic hashing ensures data hasn't been tampered with
- **Audit Logging**: Complete transaction history for compliance
- **Emergency Override**: Special emergency access protocols

## Usage Workflow

1. **Patient Registration**: Patient creates their health record on-chain
2. **Doctor Registration**: Healthcare provider registers with their credentials
3. **Access Request**: Doctor requests permission to view patient records
4. **Permission Grant**: Patient reviews and approves/denies the request
5. **Data Access**: Authorized doctor can view permitted health information
6. **Audit & Compliance**: All activities are logged for regulatory compliance

## Technical Specifications

- **Blockchain**: Stacks blockchain using Clarity smart contracts
- **Language**: Clarity (.clar files)
- **Development Tool**: Clarinet framework
- **Testing**: Comprehensive test suite with vitest
- **Configuration**: Supports Mainnet, Testnet, and Devnet deployments

## Project Structure

```
HealthNet/
├── contracts/
│   ├── patient-records.clar
│   └── doctor-access.clar
├── tests/
│   ├── patient-records_test.ts
│   └── doctor-access_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Benefits

- **Decentralized**: No single point of failure or control
- **Transparent**: All transactions are publicly verifiable
- **Secure**: Cryptographically secured health data
- **Efficient**: Direct patient-to-doctor data sharing
- **Compliant**: Designed with healthcare regulations in mind
- **Accessible**: 24/7 availability of health records

## Getting Started

1. **Install Clarinet**: Follow the Clarinet installation guide
2. **Clone Project**: Clone this HealthNet repository
3. **Check Contracts**: Run `clarinet check` to validate contract syntax
4. **Run Tests**: Execute the test suite with `npm test`
5. **Deploy**: Deploy contracts to your chosen Stacks network

## Compliance & Privacy

HealthNet is designed with healthcare data privacy regulations in mind, providing:
- Patient consent management
- Data minimization principles
- Right to erasure (where blockchain permits)
- Access logging and audit trails
- Secure data transmission

## Contributing

This project focuses on secure health data management. All contributions should maintain the highest security standards and consider healthcare compliance requirements.

---

*HealthNet: Empowering patients and healthcare providers with secure, decentralized health data sharing.*