# ERC-406 Use Cases & Value

**Author: Wiggins LYU**

**[English](USE_CASES.en.md)** | **[中文](USE_CASES.md)**

This document explains the business and product value of ERC-406’s “semi-fungible + multi-tier upgrade” design and gives typical use cases.

---

## 1. Why an “Upgrade Mechanism”?

Standard ERC-404 distinguishes only “has NFT” vs “no NFT”, not **tier/rarity**. Many applications need:

- **Hierarchy within one collection**: common / rare / legendary.
- **On-chain scarcity**: higher tiers have lower supply and cost more “token units”.
- **DeFi compatibility**: ERC20 for AMMs and lending, ERC721 for listings and display.

ERC-406 encodes **tiers and weights** in the protocol, without extra contracts or off-chain rules.

---

## 2. GameFi & Upgrade Items

### 2.1 Scenario

- One equipment type has multiple grades: white, blue, purple, orange.
- Players earn “tokens” and, at certain balances, receive an NFT item of the corresponding tier.
- Higher-tier items cost more token units on-chain (e.g. orange = 10, white = 1), matching in-game rarity.

### 2.2 Fit with ERC-406

| Need | ERC-406 |
|------|----------|
| Tradeable, listable items | ERC721-compatible; list on NFT markets. |
| Divisible / composable liquidity | ERC20 on DEX, LP, collateral. |
| On-chain tier and scarcity | Multi-tier + per-tier supply + different tokenURI. |
| Upgrade / synthesis | Weights = “token units”; logic aligns with transfer and mint/burn. |

### 2.3 Design Tips

- Map V1/V2/V3 to white/blue/purple/orange; set supply by economy (e.g. orange rarest).
- Game or contract sends the right tier NFT via `transfer` or mint when conditions are met; selling reduces balance and burns that tier’s NFT, returning id to the pool.

---

## 3. RWA Tranches

### 3.1 Scenario

- One asset pool split into risk/return tranches (e.g. senior / junior).
- Each tranche has its own supply and rules; “which tranche” must be identifiable on-chain.

### 3.2 Fit with ERC-406

| Need | ERC-406 |
|------|----------|
| Divisible, tradable shares | ERC20 fits existing DeFi. |
| Tranche identification | Different tokenId ranges and tokenURI per tier for UI and compliance. |
| Per-tranche supply cap | Fixed `erc721totalSupply*` per tier; total ERC20 matches tier weights. |

### 3.3 Design Tips

- One tier per RWA tranche; weight = multiple of smallest unit. On redemption or settlement, query `ownerOf` / holdings per tier.

---

## 4. Membership & Utility NFTs

### 4.1 Scenario

- Membership levels: Silver, Gold, Diamond with different benefits (discounts, content, governance).
- Want both “whole card” transfer (NFT) and fractional trading (ERC20).

### 4.2 Fit with ERC-406

| Need | ERC-406 |
|------|----------|
| Tier = benefit | Tier + tokenURI encode level; off/on-chain checks grant access. |
| Whole-card transfer | ERC721 transfer / safeTransferFrom. |
| Fractional liquidity | ERC20 on DEX, LP, or collateral. |

### 4.3 Design Tips

- Silver/Gold/Diamond = V1/V2/V3; weight reflects benefit (e.g. Diamond = 10 units). Verify via `ownerOf` or balance + tier holdings.

---

## 5. Collectibles & Rarity

### 5.1 Scenario

- One collection with multiple rarities (common, rare, legendary); supply decreases and value increases by tier.
- Support both fractional (ERC20) and single-NFT trading, compatible with existing markets and DEXs.

### 5.2 Fit with ERC-406

| Need | ERC-406 |
|------|----------|
| On-chain rarity | Tier supply + weight; scarcer tier = fewer ids, higher unit value. |
| ERC20/ERC721 ecosystem | Wallets, markets, DEXs integrate with minimal changes. |
| Random mint / blind box | Assign tokenId from pool (e.g. `_randomIdFromPool`). |

### 5.3 Design Tips

- Legendary = smallest supply, highest weight; common = largest supply, weight 1. Use baseTokenURI per tier for images and rarity labels.

---

## 6. Summary: Value of ERC-406

1. **Tier/rarity in the protocol**: Multi-tier NFTs and value without extra contracts.
2. **Liquidity preserved**: Same semi-fungible, DEX-friendly behavior as ERC-404.
3. **Composability**: Fits existing ERC20/ERC721 infra, GameFi, RWA, membership.
4. **Extensibility**: Tier count, weights, supply, and mint rules are project-configurable; this repo is a starting point.

If you have new use cases or patterns, share them via Issue or PR.
