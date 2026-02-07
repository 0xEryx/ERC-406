# ERC-406

**Semi-Fungible Token with Native Upgrade Tiers**

**[English](README.en.md)** | **[中文 (Chinese)](README.md)**

**Author: Wiggins LYU**

---

### Live on Ethereum Mainnet

A test contract is deployed on **Ethereum Mainnet** for a skiing game NFT item (**ski board**):

| Network | Contract Address |
|---------|------------------|
| **Ethereum Mainnet** | [`0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D`](https://etherscan.io/address/0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D) |

View contract and transactions on [Etherscan](https://etherscan.io/address/0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D).

---

ERC-406 is a **new token standard** extending [ERC-404](https://eips.ethereum.org/EIP-404) (Semi-Fungible / Figment Token) with a **chain-native upgrade tier mechanism** for NFTs. A single asset can be both divisible and liquid (ERC20) and multi-tier non-fungible (ERC721 with tiers).

---

## Table of Contents

- [Live Deployment](#live-on-ethereum-mainnet)
- [Overview](#overview)
- [Core Features](#core-features)
- [Relationship to ERC-404](#relationship-to-erc-404)
- [Upgrade Mechanism](#upgrade-mechanism)
- [Use Cases & Value](#use-cases--value)
- [Quick Start](#quick-start)
- [Repository Structure](#repository-structure)
- [Specification & Docs](#specification--docs)
- [License](#license)

---

## Overview

ERC-406 combines **semi-fungibility** with **multi-tier upgrades**:

| Capability | Description |
|------------|-------------|
| **ERC20** | Fungible: `transfer`, `approve`, `balanceOf`; integrates with DEXs and lending. |
| **ERC721** | Non-fungible: each tokenId is a unique NFT; `ownerOf`, `tokenURI`, `safeTransferFrom`. |
| **Multi-tier upgrade** | Multiple NFT tiers (e.g. V1 / V2 / V3), each with its own supply and “unit weight”, for on-chain rarity and hierarchy. |

One contract can represent **divisible liquid tokens** and **tiered NFTs** (e.g. for GameFi items, RWA tranches, membership levels).

---

## Core Features

- **Semi-fungible (Figment)**: Holding one unit of ERC20 corresponds to one NFT; transferring below one unit burns NFTs (FILO); receiving enough units mints NFTs.
- **Multi-tier NFTs**: e.g. V1 / V2 / V3 with separate `totalSupply` and tokenId ranges and different `tokenURI`s.
- **Tier weights**: Each tier has an ERC20 weight (e.g. V1=1, V2=5, V3=10); transfers and mint/burn use these weights.
- **ID pooling**: Burned NFT tokenIds return to a pool and are reused for future mints, preserving supply caps.
- **Whitelist**: DEX pools, routers, etc. can skip mint/burn for gas savings.
- **Public mint**: Configurable `publicMintItem`, mint whitelist, and per-account caps.

---

## Relationship to ERC-404

| Aspect | ERC-404 | ERC-406 |
|--------|---------|---------|
| Semi-fungible | ✅ Single tier | ✅ Multi-tier |
| NFT form | One NFT type | Tiers (e.g. V1/V2/V3) |
| Value differentiation | By tokenId only | Tier + weight (rarity/level) |
| Liquidity | Natively divisible | Same, aligned with tier weights |
| Typical use | Meme, general figment | GameFi, RWA, membership, upgrade items |

ERC-406 keeps ERC-404’s ERC20/ERC721 usage and **adds tiers and weights** so each NFT has an on-chain level/rarity.

---

## Upgrade Mechanism

### Tiers and Weights

- **V1 (base)**: 1 NFT = 1 unit of ERC20 (multiple of `_getUnit()`).
- **V2**: 1 NFT = `upgradeV2` units (e.g. 5).
- **V3**: 1 NFT = `upgradeV3` units (e.g. 10).

Example (unit = 25 with 18 decimals):

- 25 tokens → 1 V1 NFT.
- 125 tokens → 1 V2 NFT (5 × 25).
- 250 tokens → 1 V3 NFT (10 × 25).

### Mint/Burn on Transfer

- **Outgoing**: When balance decreases, the lost “units” are converted into V1/V2/V3 counts; NFTs are **burned** FILO and tokenIds return to the pool.
- **Incoming**: When balance increases, new units are converted into tier counts; NFTs are **minted** from the pool or sequential ids.

DEX trades and normal transfers thus keep tokens and multi-tier NFTs in sync.

### tokenId and tokenURI

- tokenIds are partitioned by tier (e.g. V1 `[1, erc721totalSupply]`, V2 next, then V3).
- `tokenURI(id)` returns different metadata per tier (e.g. `skadiB.json` / `skadiBV2.json` / `skadiBV3.json`).

---

## Use Cases & Value

### 1. GameFi & Upgrade Items

- **Item tiers**: Same weapon/equipment series as common, rare, legendary (V1/V2/V3).
- **Weights**: Higher tiers cost more “token units”; upgrade/synthesis logic matches tier weights.
- **Trading**: Trade tokens on DEXs or list specific-tier items as NFTs.

### 2. RWA Tranches

- **Tranches**: Same RWA class split into risk/return tiers (e.g. senior/junior) as NFT tiers.
- **Fractional**: ERC20 = divisible share; NFT = concrete certificate of a tier for compliance and settlement.

### 3. Membership & Utility NFTs

- **Tiers**: Silver / Gold / Diamond with different benefits; holding the tier NFT grants access.
- **Liquidity**: Membership can be traded as ERC20 or used as collateral while tier is encoded in the NFT.

### 4. Collectibles & Rarity

- **Rarity tiers**: Same collection with multiple tiers; scarcer tiers have lower supply and higher weight.
- **Ecosystem**: Works with existing ERC20/ERC721 wallets, marketplaces, and DEXs.

More in [docs/USE_CASES.en.md](docs/USE_CASES.en.md) (and [中文](docs/USE_CASES.md)).

---

## Quick Start

### Requirements

- [Solidity](https://soliditylang.org/) `^0.8.20`
- Optional: [Foundry](https://getfoundry.sh/) or [Hardhat](https://hardhat.org/) for build and tests

### Build

```bash
# Foundry
forge build

# Or solc
solc --optimize --abi --bin contracts/SkadiClub404.sol -o build/
```

### Deployment

Set in the constructor:

- Tier supplies: `erc721totalSupply`, `erc721totalSupplyV2`, `erc721totalSupplyV3`
- Tier weights: `upgradeV2`, `upgradeV3`
- Name, symbol, total supply, unit (in this implementation `_getUnit()` is 25 × 10^decimals)

Then use `setWhitelist`, `setMintWhitelist`, `setTokenURI`, `setFreeMint`, etc. to manage behavior.

---

## Repository Structure

```
ERC-406/
├── README.md           # This file (中文)
├── README.en.md        # English
├── LICENSE
├── .gitignore
├── contracts/
│   └── SkadiClub404.sol   # ERC-406 reference implementation
└── docs/
    ├── SPECIFICATION.md   # Spec (中文)
    ├── SPECIFICATION.en.md
    ├── USE_CASES.md      # Use cases (中文)
    └── USE_CASES.en.md
```

---

## Specification & Docs

- **[docs/SPECIFICATION.md](docs/SPECIFICATION.md)** (中文) / **[SPECIFICATION.en.md](docs/SPECIFICATION.en.md)** (EN): Protocol behavior, state, and interfaces.
- **[docs/USE_CASES.md](docs/USE_CASES.md)** (中文) / **[USE_CASES.en.md](docs/USE_CASES.en.md)** (EN): GameFi, RWA, membership, collectibles.

---

## License

This project is under the [MIT License](LICENSE), **Author: Wiggins LYU**.

---

## Contributing

Issues and Pull Requests are welcome. If you build on ERC-406, we’d love to hear about it in the README or an Issue.
