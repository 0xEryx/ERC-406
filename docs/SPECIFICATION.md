# ERC-406 规范说明

**作者 Author：Wiggins LYU**

**[English](SPECIFICATION.en.md)** | **中文**

本文档描述 ERC-406（Semi-Fungible Token with Native Upgrade Tiers）的协议行为、状态与接口，便于实现者与集成方一致理解。

---

## 1. 目标与范围

- **目标**：在 ERC-404 风格的「图币合一」基础上，为 NFT 增加**多档位（升级层级）**，使同一合约内同时表达：
  - 可拆分、可交易的 ERC20；
  - 多档位、不同权重的 ERC721。
- **范围**：定义档位、权重、铸造/销毁规则、tokenId 空间与 `tokenURI` 语义；不强制具体元数据格式。

---

## 2. 术语

| 术语 | 含义 |
|------|------|
| **单位 (unit)** | 与「1 个基础档 NFT」等价的 ERC20 数量，由实现定义（如 `_getUnit()`）。 |
| **档位 (tier)** | 如 V1 / V2 / V3，每档有独立供应上限与 tokenId 区间。 |
| **档位权重 (tier weight)** | 该档位 1 个 NFT 所代表的「单位」倍数，如 V1=1、V2=5、V3=10。 |
| **池 (pool)** | 已销毁 NFT 的 tokenId 集合，用于后续铸造时复用 id。 |

---

## 3. 状态与参数

### 3.1 全局

- `name`, `symbol`, `decimals`：同 ERC20。
- `totalSupply`：ERC20 总供应量（固定或由实现决定）。
- `balanceOf[address]`：某地址的 ERC20 余额。

### 3.2 档位与供应

- 每档位具有：
  - **供应上限**：如 `erc721totalSupply`, `erc721totalSupplyV2`, `erc721totalSupplyV3`。
  - **权重**：如 `upgradeV2`, `upgradeV3`（V1 隐含为 1）。
- **tokenId 空间**：按档位连续分段，例如：
  - V1: `[1, erc721totalSupply]`
  - V2: `(erc721totalSupply, erc721totalSupply + erc721totalSupplyV2]`
  - V3: 同理向后延伸。

### 3.3 所有权与池

- 每个 tokenId 有唯一当前所有者（`_ownerOf` / `_ownerOfV2` / `_ownerOfV3` 等）。
- 当 NFT 被销毁时，tokenId 应回收到对应档位的 **id 池**，供后续铸造使用。
- 铸造时优先使用「未使用过的顺序 id」，若该档位已用满则从池中取 id。

### 3.4 白名单与配置

- **whitelist**：若地址在 whitelist 中，在 ERC20 转账时**不**触发该地址的铸造/销毁（用于 DEX 池、路由等）。
- **mintWhitelist** / **freeMint**：用于公开铸造的权限与开关。
- 其他实现可增加：铸造费用、每账户上限、base URI 等。

---

## 4. 核心行为

### 4.1 单位与权重换算

- 设 `unit = _getUnit()`（1 个 V1 NFT 对应的 ERC20 数量）。
- 1 个 V1 NFT ⇔ `1 * unit` ERC20。
- 1 个 V2 NFT ⇔ `upgradeV2 * unit` ERC20。
- 1 个 V3 NFT ⇔ `upgradeV3 * unit` ERC20。

转账时「余额变化」应换算成「单位变化」，再按权重分解为各档位 NFT 的铸造/销毁数量。

### 4.2 铸造规则（余额增加且接收方非 whitelist）

- 计算本次增加的「单位数」：`deltaUnits = (balanceOf[to] / unit) - (balanceBeforeReceiver / unit)`。
- 将 `deltaUnits` 按权重分解为 V1、V2、V3 的个数（实现可采用类似「先模 upgradeV2 得 V1，再除 upgradeV2 再模 (upgradeV3/upgradeV2) 得 V2，余为 V3」）。
- 按档位依次铸造：每档从该档的 id 池或顺序 id 分配 tokenId，更新所有权并 `emit Transfer(address(0), to, id)`。

### 4.3 销毁规则（余额减少且发送方非 whitelist）

- 计算本次减少的单位数：`deltaUnits = (balanceBeforeSender / unit) - (balanceOf[from] / unit)`。
- 按与铸造相同的权重分解得到各档位要销毁的数量。
- 每档按 **FILO**（最后拥有的先销毁）从该地址的该档位 NFT 列表中取 tokenId，销毁并回收 id 到池，`emit Transfer(from, address(0), id)`。

### 4.4 整枚 NFT 转账（transferFrom 按 id）

- 若 `amountOrId` 在有效 tokenId 范围内，则视为 NFT 转账：
  - 校验 `from` 为该 id 的 owner，扣减/增加对应权重的 ERC20（`balanceOf`），更新该 id 的 owner 与 `_owned` 列表。
  - 若为 ERC721 接收方（合约），应使用 `safeTransferFrom` 并检查 `onERC721Received`。
- 否则视为 ERC20 `transferFrom`，扣减 allowance 并执行 `_transfer`。

### 4.5 ERC20 转账（transfer / transferFrom 按金额）

- 更新 `balanceOf[from]` 与 `balanceOf[to]`。
- 对 `from` 执行销毁逻辑（非 whitelist）。
- 对 `to` 执行铸造逻辑（非 whitelist）。
- 发出 `ERC20Transfer(from, to, amount)`。

---

## 5. 接口要求

### 5.1 ERC20 兼容

- `transfer(address to, uint256 amount) returns (bool)`
- `transferFrom(address from, address to, uint256 amountOrId)`  
  - 当 `amountOrId` 在 tokenId 范围内时作为 NFT 转账，否则作为金额转账。
- `approve(address spender, uint256 amountOrId)`  
  - 当 `amountOrId` 为有效 tokenId 时表示 NFT 的 approve，否则为 ERC20 allowance。
- `balanceOf(address)`, `allowance(address, address)`

### 5.2 ERC721 兼容

- `ownerOf(uint256 id) returns (address)`  
  - 根据 id 所在档位区间查询对应 `_ownerOf*`。
- `tokenURI(uint256 id) returns (string)`  
  - 根据 id 所在档位返回不同元数据 URI（如不同 json 文件名）。
- `getApproved(uint256 id)`, `isApprovedForAll(address, address)`
- `setApprovalForAll(address operator, bool approved)`
- `safeTransferFrom(address from, address to, uint256 id)` 及带 `data` 重载  
  - 若接收方为合约，必须调用 `onERC721Received` 并校验返回值。

### 5.3 事件

- `Transfer(address indexed from, address indexed to, uint256 indexed id)`：NFT 铸造/销毁/转账。
- `ERC20Transfer(address indexed from, address indexed to, uint256 amount)`：ERC20 数量变动。
- `Approval` / `ApprovalForAll`：与 ERC20/ERC721 一致。

### 5.4 错误

实现应定义清晰错误（如 `NotFound`, `InvalidSender`, `PoolIsEmpty`, `UnsafeRecipient` 等），便于前端与集成方处理。

---

## 6. 安全与约束

- **whitelist**：仅当目标余额为 0 时允许修改 whitelist，避免余额与 NFT 档位不一致。
- **池空**：当某档位既无可用顺序 id 又无池中 id 时，不应允许再铸造该档位，应 revert（如 `PoolIsEmpty`）。
- **权重比**：要求 `upgradeV3 % upgradeV2 == 0`，以便单位分解为整数个 V1/V2/V3（当前实现即如此）。

---

## 7. 参考实现

本仓库中的 `contracts/SkadiClub404.sol` 为 ERC-406 的参考实现，包含：

- 三档位（V1 / V2 / V3）、独立供应与权重；
- 池化 tokenId 与 FILO 铸造/销毁；
- whitelist、mintWhitelist、publicMintItem、setTokenURI 等扩展功能。

实现细节（如 `_getUnit()` 固定为 25 * 10^decimals、具体权重与供应量）为示例，其他项目可按需调整档位数、权重与供应曲线。
