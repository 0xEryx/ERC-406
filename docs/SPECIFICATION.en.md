# ERC-406 Specification

**Author: Wiggins LYU**

**[English](SPECIFICATION.en.md)** | **[中文](SPECIFICATION.md)**

This document describes the protocol behavior, state, and interfaces of ERC-406 (Semi-Fungible Token with Native Upgrade Tiers) for implementers and integrators.

---

## 1. Goals and Scope

- **Goals**: Extend ERC-404-style semi-fungibility with **multi-tier (upgrade) NFTs**, so one contract expresses:
  - Divisible, tradable ERC20;
  - Multi-tier ERC721 with different weights per tier.
- **Scope**: Tier definitions, weights, mint/burn rules, tokenId space, and `tokenURI` semantics; metadata format is not mandated.

---

## 2. Terminology

| Term | Meaning |
|------|---------|
| **Unit** | ERC20 amount equivalent to one base-tier NFT (e.g. `_getUnit()`). |
| **Tier** | e.g. V1 / V2 / V3; each has its own supply cap and tokenId range. |
| **Tier weight** | Multiplier of “units” per NFT in that tier (e.g. V1=1, V2=5, V3=10). |
| **Pool** | Set of tokenIds from burned NFTs, reused when minting. |

---

## 3. State and Parameters

### 3.1 Global

- `name`, `symbol`, `decimals`: as in ERC20.
- `totalSupply`: total ERC20 supply.
- `balanceOf[address]`: ERC20 balance.

### 3.2 Tiers and Supply

- Each tier has:
  - **Supply cap**: e.g. `erc721totalSupply`, `erc721totalSupplyV2`, `erc721totalSupplyV3`.
  - **Weight**: e.g. `upgradeV2`, `upgradeV3` (V1 implied 1).
- **tokenId space**: contiguous per tier, e.g. V1 `[1, erc721totalSupply]`, V2 next, then V3.

### 3.3 Ownership and Pools

- Each tokenId has a single owner (`_ownerOf` / `_ownerOfV2` / `_ownerOfV3`).
- When an NFT is burned, its tokenId is returned to that tier’s **id pool** for future mints.
- Minting prefers unused sequential ids; when the tier is exhausted, ids are taken from the pool.

### 3.4 Whitelist and Config

- **whitelist**: Addresses in whitelist do **not** trigger mint/burn on ERC20 transfer (e.g. DEX pools, routers).
- **mintWhitelist** / **freeMint**: for public mint access and toggles.

---

## 4. Core Behavior

### 4.1 Units and Weights

- Let `unit = _getUnit()` (ERC20 amount for one V1 NFT).
- 1 V1 NFT ⇔ `1 * unit` ERC20.
- 1 V2 NFT ⇔ `upgradeV2 * unit` ERC20.
- 1 V3 NFT ⇔ `upgradeV3 * unit` ERC20.

Transfer “balance change” is converted to “unit change”, then decomposed into per-tier mint/burn counts.

### 4.2 Mint Rule (balance increase, receiver not whitelisted)

- Compute new units: `deltaUnits = (balanceOf[to] / unit) - (balanceBeforeReceiver / unit)`.
- Decompose `deltaUnits` into V1, V2, V3 counts (e.g. modulo `upgradeV2` for V1, then divide by `upgradeV2`, modulo `(upgradeV3/upgradeV2)` for V2, remainder V3).
- Mint per tier: assign tokenId from pool or sequential id, update ownership, `emit Transfer(address(0), to, id)`.

### 4.3 Burn Rule (balance decrease, sender not whitelisted)

- Compute lost units: `deltaUnits = (balanceBeforeSender / unit) - (balanceOf[from] / unit)`.
- Same decomposition as mint for each tier.
- Per tier, **FILO**: take tokenId from that address’s list for that tier, burn, return id to pool, `emit Transfer(from, address(0), id)`.

### 4.4 Whole-NFT Transfer (transferFrom by id)

- If `amountOrId` is in valid tokenId range, treat as NFT transfer: check `from` is owner, adjust ERC20 by tier weight, update owner and `_owned` lists. Use `safeTransferFrom` and `onERC721Received` for contract receivers.
- Otherwise ERC20 `transferFrom`: deduct allowance and run `_transfer`.

### 4.5 ERC20 Transfer (transfer / transferFrom by amount)

- Update `balanceOf[from]` and `balanceOf[to]`.
- Run burn logic for `from` (if not whitelisted).
- Run mint logic for `to` (if not whitelisted).
- Emit `ERC20Transfer(from, to, amount)`.

---

## 5. Interface Requirements

### 5.1 ERC20

- `transfer(to, amount)`, `transferFrom(from, to, amountOrId)` (id range ⇒ NFT transfer).
- `approve(spender, amountOrId)` (id ⇒ NFT approve, else allowance).
- `balanceOf`, `allowance`.

### 5.2 ERC721

- `ownerOf(id)` (dispatch by tier).
- `tokenURI(id)` (per-tier URI).
- `getApproved`, `isApprovedForAll`, `setApprovalForAll`.
- `safeTransferFrom` (with `onERC721Received` check for contracts).

### 5.3 Events

- `Transfer(from, to, id)` for NFT mint/burn/transfer.
- `ERC20Transfer(from, to, amount)`.
- `Approval` / `ApprovalForAll`.

### 5.4 Errors

Define clear errors (e.g. `NotFound`, `InvalidSender`, `PoolIsEmpty`, `UnsafeRecipient`).

---

## 6. Safety and Constraints

- **whitelist**: Only allow changes when target balance is 0.
- **Empty pool**: Revert (e.g. `PoolIsEmpty`) when a tier has no sequential id and no pool id.
- **Weight ratio**: Require `upgradeV3 % upgradeV2 == 0` so unit decomposition is integral.

---

## 7. Reference Implementation

`contracts/SkadiClub404.sol` in this repo is the reference implementation: three tiers (V1/V2/V3), id pooling, FILO mint/burn, whitelist, mintWhitelist, publicMintItem, setTokenURI. Details like `_getUnit()` and supply are examples; projects can customize tiers, weights, and supply curves.
