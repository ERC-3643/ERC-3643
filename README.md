# T-REX : Token for Regulated EXchanges

![GitHub](https://img.shields.io/github/license/ERC-3643/ERC-3643?color=green)
![GitHub release (latest by date)](https://img.shields.io/github/v/release/ERC-3643/ERC-3643)
![GitHub Workflow Status (branch)](https://img.shields.io/github/actions/workflow/status/ERC-3643/ERC-3643/test.yml?branch=main)
![GitHub repo size](https://img.shields.io/github/repo-size/ERC-3643/ERC-3643)
![GitHub Release Date](https://img.shields.io/github/release-date/ERC-3643/ERC-3643)




----

<br><br>

<p align="center">
  <a href="https://tokeny.com/erc3643-whitepaper/">
  <img src="./docs/img/T-REX.png" width="150" title="t-rex">
  </a>
</p>


## Overview

The T-REX (Token for Regulated EXchanges) protocol is a comprehensive suite of Solidity smart contracts,
implementing the [ERC-3643 standard](https://eips.ethereum.org/EIPS/eip-3643) and designed to enable the issuance, management, and transfer of security
tokens in
compliance with regulations. It ensures secure and compliant transactions for all parties involved in the token exchange.

## Key Components

The T-REX protocol consists of several key components:

- **[ONCHAINID](https://github.com/onchain-id/solidity)**: A smart contract deployed by a user to interact with the security token or any other application
  where an on-chain identity may be relevant. It stores keys and claims related to a specific identity.

- **Trusted Issuers Registry**: This contract houses the addresses of all trusted claim issuers associated with a specific token.

- **Claim Topics Registry**: This contract maintains a list of all trusted claim topics related to the security token.

- **Identity Registry**: This contract holds the identity contract addresses of all eligible users authorized to hold the token. It is responsible for claim verification.

- **Compliance Smart Contract**: This contract independently operates to check whether a transfer is in compliance with the established rules for the token.

- **Security Token Contract**: This contract interacts with the Identity Registry to check the eligibility status of investors, enabling token holding and transactions.

## Getting Started

1. Clone the repository: `git clone https://github.com/ERC-3643/ERC-3643.git`
2. Install [Foundry](https://getfoundry.sh/) if you haven't already
3. Install dependencies: `forge soldeer install`
4. Compile the contracts: `forge build`
5. Run tests: `forge test`

## Development

This project uses **Foundry** for development and testing.

### Prerequisites

- **Foundry** - Install from [getfoundry.sh](https://getfoundry.sh/)
- **Node.js** - Only for the git hooks (`npm install` sets them up) and for publishing the npm package

### Installation

```bash
# Install Foundry dependencies via Soldeer
forge soldeer install
```

Soldeer installs OpenZeppelin Contracts 4.9.6, OpenZeppelin Contracts Upgradeable 4.9.6, ONCHAINID 2.2.1 and
forge-std at the revisions pinned in `soldeer.lock`.

### Build Commands

```bash
forge build              # Compile contracts
forge build --sizes      # Compile and check the contract size limits
```

### Testing

```bash
forge test               # Run every test
npm run test:core        # Unit and integration tests only, without the fuzz and invariant campaigns
forge test --gas-report  # Run tests with gas report
```

Tests are written in Solidity, in four layers:

- `test/unit` tests a contract on its own.
- `test/integration` starts every test from a complete T-REX suite deployed by
  `test/integration/helpers/TREXSuiteTest.sol`; the gateway tests add a gateway in front of the factory with
  `TREXGatewayTestBase.sol`, next to it. The test doubles in `test/integration/mocks` reach the guards a real
  suite never triggers: an implementation without `init`, an identity registry that verifies every address, and a
  module on each module base.
- `test/fuzz` checks stateless properties over random inputs, 2,000 runs each: the balance, allowance and freeze
  arithmetic of the token, the gateway fees, the factory salts, the registries, and every restricted entry point
  refusing a caller without the role.
- `test/invariant` runs stateful campaigns, 256 runs of 64 random calls, driven by the handlers in
  `test/invariant/handlers`: the token with its pause, freeze, eligibility and compliance gates and wallet recovery,
  the module set of a compliance, the trusted issuers registry, and two identity registries sharing one storage.

Each test contract opens with a header that says what it tests and from which state, and the conventions for new tests
are in [CONTRIBUTING.md](CONTRIBUTING.md#writing-tests).

### Coverage

```bash
npm run coverage         # terminal summary
npm run coverage:report  # LCOV + HTML report, then opens it
```

`npm run coverage` prints a terminal summary with coverage percentages. Tests, dependencies, the legacy compliance
contracts and the test contracts in `contracts/_testContracts` are excluded from the report.

The unit and integration tests alone cover every branch and every function in scope, and every line but one: forge
never counts the loop initializer `claimTopic = 0` in `IdentityRegistry.isVerified`, although the loop condition right
after it is evaluated on every call that reaches the loop.

`npm run coverage:report` additionally writes an LCOV report to `coverage/lcov.info` for CI/CD
integration and an HTML report to `coverage/report/index.html` for interactive viewing.

**Note:** The HTML report needs `lcov` installed:

```bash
brew install lcov  # macOS
```

### Formatting and Linting

```bash
forge fmt --check        # Check the formatting of the tests (contracts/ is left as audited)
forge lint               # Lint the contracts
```

### Flatten Contracts

```bash
forge flatten <contract-path>  # Flatten a contract
```

### Project Structure

```
├── contracts/            # Solidity contracts
├── test/
│   ├── unit/             # Foundry tests of a contract on its own
│   ├── integration/      # Foundry tests on a complete T-REX suite
│   ├── fuzz/             # Stateless property tests
│   └── invariant/        # Stateful invariant campaigns and their handlers
├── foundry.toml          # Foundry configuration
├── soldeer.lock          # Dependency lock file
└── docs/                 # Documentation files
```

### npm Package

The package ships `contracts/` and the Foundry build in `out/`. `require('@erc3643org/erc-3643')` returns the ABI and
bytecode of each contract, as it did with the Hardhat build.

## Documentation

For a detailed understanding of the T-REX protocol, please refer to the [whitepaper](./docs/TREX-WhitePaper.pdf).
All functions of T-REX smart contracts are described in the [T-REX documentation](https://docs.tokeny.com/docs/smart-contracts)

## Contributing

We welcome contributions from the community. Please refer to the [CONTRIBUTING](./CONTRIBUTING.md) guide for more details.

## License

This project is licensed under the [GNU General Public License v3.0](./LICENSE.md).

----

<div style="padding: 16px;">
   <a href="https://tokeny.com/wp-content/uploads/2023/04/Tokeny_TREX-v4_SC_Audit_Report.pdf" target="_blank">
       <img src="https://hacken.io/wp-content/uploads/2023/02/ColorWBTypeSmartContractAuditBackFilled.png" alt="Proofed by Hacken - Smart contract audit" style="width: 258px; height: 100px;">
   </a>
</div>

----
