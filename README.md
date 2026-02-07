# ERC-406

**Semi-Fungible Token with Native Upgrade Tiers**

**[English](README.en.md)** | **中文**

**作者 Author：Wiggins LYU**

---

### 主网部署 Live on Ethereum Mainnet

已在**以太坊主网**部署测试合约，用于滑雪类游戏的 NFT 道具（**滑雪板**）：

| 网络 | 合约地址 |
|------|----------|
| **Ethereum Mainnet** | [`0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D`](https://etherscan.io/address/0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D) |

可在 [Etherscan](https://etherscan.io/address/0x99c458637bF307899135EB5EBB5FBB1d62cc2b4D) 查看合约与交易。

---

ERC-406 是在 [ERC-404](https://eips.ethereum.org/EIP-404) 图币合一（Semi-Fungible / Figment Token）基础上扩展的**新代币规范**，为 NFT 增加**链上升级层级机制**，使同一资产同时具备可拆分流动性（ERC20）与多档位非同质化（ERC721 + 多档位）能力。

---

## 目录

- [主网部署](#主网部署-live-on-ethereum-mainnet)
- [概述](#概述)
- [核心特性](#核心特性)
- [与 ERC-404 的关系](#与-erc-404-的关系)
- [升级机制说明](#升级机制说明)
- [应用场景与价值](#应用场景与价值)
- [快速开始](#快速开始)
- [仓库结构](#仓库结构)
- [规范与文档](#规范与文档)
- [许可证](#许可证)

---

## 概述

ERC-406 将「图币合一」与「**多档位升级**」结合：

| 能力 | 说明 |
|------|------|
| **ERC20** | 同质化代币：`transfer`、`approve`、`balanceOf`，可与 DEX、借贷等协议无缝集成。 |
| **ERC721** | 非同质化：每个 tokenId 对应唯一 NFT，支持 `ownerOf`、`tokenURI`、`safeTransferFrom`。 |
| **多档位升级** | 多个 NFT 档位（如 V1 / V2 / V3），每档有独立供应量与「单位价值倍数」，实现链上层级与稀缺性。 |

因此，同一合约内既可以是**可分割的流动性代币**，也可以是**不同稀有度/等级的 NFT**，适合 GameFi 道具、RWA 分级、会员等级等场景。

---

## 核心特性

- **图币合一**：持有一单位 ERC20 即对应一枚 NFT；转出不足一单位时 NFT 被销毁（FILO），转入凑满单位时自动铸造 NFT。
- **多档位 NFT**：例如 V1 / V2 / V3 三档，每档独立 `totalSupply` 与 `tokenId` 区间，对应不同 `tokenURI`。
- **档位权重**：不同档位对应不同 ERC20 权重（如 V1=1、V2=5、V3=10），转账与铸造/销毁按权重换算。
- **池化 ID**：NFT 销毁后 tokenId 回收到池中，下次铸造时从池中随机或顺序分配，保证供应上限与公平性。
- **白名单**：对 DEX 池、路由等地址可跳过铸造/销毁以节省 gas。
- **公开铸造**：支持付费 `publicMintItem`、铸造白名单与每账户上限等配置。

---

## 与 ERC-404 的关系

| 维度 | ERC-404 | ERC-406 |
|------|---------|---------|
| 图币合一 | ✅ 单档位 | ✅ 多档位 |
| NFT 形态 | 单一类型 NFT | 多档位（如 V1/V2/V3） |
| 价值区分 | 仅靠 tokenId | 档位 + 权重（稀有度/等级） |
| 流动性 | 原生可拆分 | 同左，且与档位权重一致 |
| 典型用途 | Meme、普适图币 | GameFi、RWA、会员、升级道具 |

ERC-406 在兼容 ERC-404 的 ERC20/ERC721 使用方式前提下，**增加档位与权重**，使「一枚 NFT」在协议层就具备等级/稀有度语义。

---

## 升级机制说明

### 档位与权重

- **V1（基础档）**：1 个 NFT = 1 个单位 ERC20（`_getUnit()` 的倍数）。
- **V2**：1 个 NFT = `upgradeV2` 个单位（例如 5）。
- **V3**：1 个 NFT = `upgradeV3` 个单位（例如 10）。

示例（单位 = 25 个最小精度时）：

- 持有 25 代币 → 可对应 1 个 V1 NFT。  
- 持有 125 代币 → 可对应 1 个 V2 NFT（5 × 25）。  
- 持有 250 代币 → 可对应 1 个 V3 NFT（10 × 25）。

### 转账时的铸造/销毁

- **转出**：余额减少时，按「减少的单位数」换算成 V1/V2/V3 数量，从对应档位 **FILO 销毁** NFT，tokenId 回收到池。
- **转入**：余额增加时，按「增加的单位数」换算成各档位数量，从池中或顺序 **铸造** 对应档位 NFT。

这样，DEX 买卖、普通转账都会自动在「代币」与「多档位 NFT」之间一致地转换。

### tokenId 与 tokenURI

- tokenId 按档位分段：例如 V1 用 `[1, erc721totalSupply]`，V2 用 `(erc721totalSupply, erc721totalSupply+erc721totalSupplyV2]`，V3 同理。
- `tokenURI(id)` 根据 id 所在区间返回不同元数据（如 `skadiB.json` / `skadiBV2.json` / `skadiBV3.json`），便于区分等级与展示。

---

## 应用场景与价值

### 1. GameFi 与升级道具

- **道具等级**：同一系列武器/装备分为普通、稀有、传说等档位，对应 V1/V2/V3。
- **数值与权重**：高等级道具占用更多「代币单位」，合成/升级时消耗或产出更多代币，与档位权重一致。
- **交易**：既可以在 DEX 交易代币获得流动性，也可以以 NFT 形式在市场上交易具体等级道具。

### 2. RWA（真实世界资产）分级

- **资产档位**：将同一类 RWA 分为不同风险/收益档（如优先/劣后），对应不同 NFT 档位。
- **份额化**：ERC20 代表可拆分份额，NFT 代表「某一档位的具体凭证」，便于合规与清算时的档位识别。

### 3. 会员与权益 NFT

- **等级体系**：银/金/钻石等会员对应不同档位，持有对应档位 NFT 即可享受不同权益。
- **流动性**：会员权益可拆成 ERC20 交易或作为抵押物，同时保留「等级」信息在 NFT 档位中。

### 4. 收藏与稀有度

- **稀有度分层**：同一系列多档位，稀缺档位供应量更少、权重更高，价格与流动性由市场与权重共同决定。
- **兼容现有基础设施**：仍可接入现有 ERC20/ERC721 钱包、市场与 DEX。

更多场景与设计考量见 [docs/USE_CASES.md](docs/USE_CASES.md)（[English](docs/USE_CASES.en.md)）。

---

## 快速开始

### 环境要求

- [Solidity](https://soliditylang.org/) `^0.8.20`
- 可选：[Foundry](https://getfoundry.sh/) 或 [Hardhat](https://hardhat.org/) 用于编译与测试

### 编译

```bash
# Foundry
forge build

# 或使用 solc
solc --optimize --abi --bin contracts/SkadiClub404.sol -o build/
```

### 部署与参数

部署时在构造函数中设定：

- 各档位供应量：`erc721totalSupply`、`erc721totalSupplyV2`、`erc721totalSupplyV3`
- 档位权重：`upgradeV2`、`upgradeV3`
- 名称、符号、总供应量、单位（本实现中 `_getUnit()` 为 25 × 10^decimals）

之后可通过 `setWhitelist`、`setMintWhitelist`、`setTokenURI`、`setFreeMint` 等管理合约行为。

---

## 仓库结构

```
ERC-406/
├── README.md                 # 本文件（中文）
├── README.en.md              # English
├── LICENSE
├── .gitignore
├── contracts/
│   └── SkadiClub404.sol      # ERC-406 参考实现
└── docs/
    ├── SPECIFICATION.md      # 规范说明（中文）
    ├── SPECIFICATION.en.md   # English
    ├── USE_CASES.md          # 应用场景（中文）
    └── USE_CASES.en.md       # English
```

---

## 规范与文档

- **[docs/SPECIFICATION.md](docs/SPECIFICATION.md)**（[EN](docs/SPECIFICATION.en.md)）：ERC-406 的接口、状态与行为规范。
- **[docs/USE_CASES.md](docs/USE_CASES.md)**（[EN](docs/USE_CASES.en.md)）：典型应用场景与设计考量。

---

## 许可证

本项目采用 [MIT License](LICENSE)，作者 **Wiggins LYU**。合约内的 SPDX 标识以仓库根目录 LICENSE 为准。

---

## 贡献与讨论

欢迎通过 Issue 与 Pull Request 参与规范讨论与实现改进。若您在使用 ERC-406 做产品，也欢迎在 README 或 Issue 中注明，便于生态汇总。
