// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title ERC-406 Reference Implementation (SkadiClub404)
/// @author Wiggins LYU
/// @notice Semi-fungible token with native upgrade tiers (ERC404 + Upgrade Mechanism)
/// @dev See docs/SPECIFICATION.md for the ERC-406 protocol specification.

abstract contract Ownable {
    event OwnershipTransferred(address indexed user, address indexed newOwner);

    error Unauthorized();
    error InvalidOwner();

    address public owner;

    modifier onlyOwner() virtual {
        if (msg.sender != owner) revert Unauthorized();

        _;
    }

    constructor(address _owner) {
        if (_owner == address(0)) revert InvalidOwner();

        owner = _owner;

        emit OwnershipTransferred(address(0), _owner);
    }

    function transferOwnership(address _owner) public virtual onlyOwner {
        if (_owner == address(0)) revert InvalidOwner();

        owner = _owner;

        emit OwnershipTransferred(msg.sender, _owner);
    }

    function revokeOwnership() public virtual onlyOwner {
        owner = address(0);

        emit OwnershipTransferred(msg.sender, address(0));
    }
}

abstract contract ERC721Receiver {
    function onERC721Received(
        address,
        address,
        uint256,
        bytes calldata
    ) external virtual returns (bytes4) {
        return ERC721Receiver.onERC721Received.selector;
    }
}

/// @notice ERC-406: Semi-fungible token with upgrade tiers.
///         Gas-efficient mixed ERC20 / ERC721 with native liquidity,
///         fractionalization, and multi-tier NFT upgrade mechanism.
///
///         Built on ERC404 concepts with native support for tiered NFTs
///         (e.g. V1 / V2 / V3) where higher tiers represent more value per NFT.
///
contract SkadiClub404 is Ownable {
    // Events
    event ERC20Transfer(
        address indexed from,
        address indexed to,
        uint256 amount
    );
    event Approval(
        address indexed owner,
        address indexed spender,
        uint256 amount
    );
    event Transfer(
        address indexed from,
        address indexed to,
        uint256 indexed id
    );
    event ERC721Approval(
        address indexed owner,
        address indexed spender,
        uint256 indexed id
    );
    event ApprovalForAll(
        address indexed owner,
        address indexed operator,
        bool approved
    );

    // Errors
    error NotFound();
    error AlreadyExists();
    error InvalidRecipient();
    error InvalidSender();
    error UnsafeRecipient();
    error InvalidId();
    error IdNotAssigned();
    error PoolIsEmpty();
    error InvalidSetWhitelistCondition();

    // Metadata
    string public name;
    string public symbol;
    uint8 public immutable decimals;
    uint256 public immutable totalSupply;

    string public baseTokenURI =
        "ipfs://QmYE8J4tpLLFXhA5zKEFqzjqjqevDQDgUw6ZXLXQiDB7z2/";

    /// @dev Upgrade weight: V2 = upgradeV2 units, V3 = upgradeV3 units per NFT
    uint256 public upgradeV2;
    uint256 public upgradeV3;

    uint256 public erc721totalSupply;
    uint256 public erc721totalSupplyV2;
    uint256 public erc721totalSupplyV3;

    uint256[] public tokenIdPool;
    uint256[] public tokenIdPoolV2;
    uint256[] public tokenIdPoolV3;

    uint256 public maxMintedId;
    uint256 public maxMintedIdV2;
    uint256 public maxMintedIdV3;

    uint256 public constant TRANSFER_FEE = 10000 gwei;
    uint256 public MAX_MINT_ALLOW = 1000 ether;
    address public constant PUBLIC_SELL_ADDRESS =
        0x4E063f5f51bdB7A1b5B62a691a8A5bf28Fb395fD;

    mapping(uint256 => bool) private idAssigned;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(uint256 => address) public getApproved;
    mapping(address => mapping(address => bool)) public isApprovedForAll;

    mapping(uint256 => address) internal _ownerOf;
    mapping(uint256 => address) internal _ownerOfV2;
    mapping(uint256 => address) internal _ownerOfV3;

    mapping(address => uint256[]) internal _owned;
    mapping(address => uint256[]) internal _ownedV2;
    mapping(address => uint256[]) internal _ownedV3;
    mapping(uint256 => uint256) internal _ownedIndex;

    mapping(address => bool) public whitelist;
    mapping(address => bool) public mintWhitelist;
    bool public freeMint = false;

    constructor() Ownable(msg.sender) {
        name = "SkadiClub";
        symbol = "SkadiB";
        decimals = 18;
        erc721totalSupply = 40000;
        erc721totalSupplyV2 = 20000;
        erc721totalSupplyV3 = 10000;
        maxMintedIdV2 = 40000;
        maxMintedIdV3 = 60000;
        upgradeV2 = 5;
        upgradeV3 = 10;
        totalSupply = 1000000 * (10**decimals);
        whitelist[msg.sender] = true;
        whitelist[address(this)] = true;
        balanceOf[msg.sender] = totalSupply;
    }

    function setWhitelist(address target, bool state) public onlyOwner {
        if (balanceOf[target] > 0) {
            revert InvalidSetWhitelistCondition();
        }
        whitelist[target] = state;
    }

    function setMintWhitelist(address target, bool state) public onlyOwner {
        mintWhitelist[target] = state;
    }

    function setFreeMint(bool state) public onlyOwner {
        freeMint = state;
    }

    function setMaxMintAllow(uint256 num) public onlyOwner {
        MAX_MINT_ALLOW = num;
    }

    function ownerOf(uint256 id)
        public
        view
        returns (address owner)
    {
        if (id < erc721totalSupply) {
            owner = _ownerOf[id];
        } else if (id < erc721totalSupply+erc721totalSupplyV2) {
            owner = _ownerOfV2[id];
        } else {
            owner = _ownerOfV3[id];
        }
        if (owner == address(0)) {
            revert NotFound();
        }
    }

    function setTokenURI(string memory _tokenURI) public onlyOwner {
        baseTokenURI = _tokenURI;
    }

    function tokenURI(uint256 id) public view returns (string memory) {
        if (id >= totalSupply || id <= 0) {
            revert InvalidId();
        }
        if (id < erc721totalSupply)
            return string.concat(baseTokenURI, "skadiB.json");
        else if (
            id > erc721totalSupply &&
            id < (erc721totalSupply + erc721totalSupplyV2)
        ) return string.concat(baseTokenURI, "skadiBV2.json");
        else if (
            (id > (erc721totalSupply + erc721totalSupplyV2) &&
                id <
                (erc721totalSupply + erc721totalSupplyV2 + erc721totalSupplyV3))
        ) return string.concat(baseTokenURI, "skadiBV3.json");
        else return string.concat(baseTokenURI, "null");
    }

    function approve(address spender, uint256 amountOrId)
        public
        returns (bool)
    {
        if (
            (amountOrId <= maxMintedId ||
                (erc721totalSupply < amountOrId &&
                    amountOrId <= maxMintedIdV2) ||
                (erc721totalSupply + erc721totalSupplyV2 < amountOrId &&
                    amountOrId <= maxMintedIdV3)) && amountOrId > 0
        ) {
            address owner = _ownerOf[amountOrId];
            if (msg.sender != owner && !isApprovedForAll[owner][msg.sender]) {
                revert Unauthorized();
            }
            getApproved[amountOrId] = spender;
            emit Approval(owner, spender, amountOrId);
        } else {
            allowance[msg.sender][spender] = amountOrId;
            emit Approval(msg.sender, spender, amountOrId);
        }
        return true;
    }

    function setApprovalForAll(address operator, bool approved) public {
        isApprovedForAll[msg.sender][operator] = approved;
        emit ApprovalForAll(msg.sender, operator, approved);
    }

    function transferFrom(
        address from,
        address to,
        uint256 amountOrId
    ) public {
        if (to == address(0)) {
            revert InvalidRecipient();
        }
        if (
            amountOrId <
            erc721totalSupply + erc721totalSupplyV2 + erc721totalSupplyV3
        ) {
            if (
                msg.sender != from &&
                !isApprovedForAll[from][msg.sender] &&
                msg.sender != getApproved[amountOrId]
            ) {
                revert Unauthorized();
            }
            uint256 updatedId;
            if (amountOrId < erc721totalSupply) {
                if (from != _ownerOf[amountOrId]) {
                    revert InvalidSender();
                }
                balanceOf[from] -= _getUnit();
                unchecked {
                    balanceOf[to] += _getUnit();
                }
                _ownerOf[amountOrId] = to;
                updatedId = _owned[from][_owned[from].length - 1];
                _owned[from][_ownedIndex[amountOrId]] = updatedId;
                _owned[from].pop();

                _owned[to].push(amountOrId);
                _ownedIndex[amountOrId] = _owned[to].length - 1;
            } else if (amountOrId < erc721totalSupply + erc721totalSupplyV2) {
                if (from != _ownerOfV2[amountOrId]) {
                    revert InvalidSender();
                }
                balanceOf[from] -= upgradeV2 * _getUnit();
                unchecked {
                    balanceOf[to] += upgradeV2 * _getUnit();
                }
                _ownerOfV2[amountOrId] = to;
                updatedId = _ownedV2[from][_ownedV2[from].length - 1];
                _ownedV2[from][_ownedIndex[amountOrId]] = updatedId;
                _ownedV2[from].pop();

                _ownedV2[to].push(amountOrId);
                _ownedIndex[amountOrId] = _ownedV2[to].length - 1;
            } else if (
                amountOrId <
                erc721totalSupply + erc721totalSupplyV2 + erc721totalSupplyV3
            ) {
                if (from != _ownerOfV3[amountOrId]) {
                    revert InvalidSender();
                }
                balanceOf[from] -= upgradeV3 * _getUnit();
                unchecked {
                    balanceOf[to] += upgradeV3 * _getUnit();
                }
                _ownerOfV3[amountOrId] = to;
                updatedId = _ownedV3[from][_ownedV3[from].length - 1];
                _ownedV3[from][_ownedIndex[amountOrId]] = updatedId;
                _ownedV3[from].pop();

                _ownedV3[to].push(amountOrId);
                _ownedIndex[amountOrId] = _ownedV3[to].length - 1;
            }
            delete getApproved[amountOrId];
            _ownedIndex[updatedId] = _ownedIndex[amountOrId];
            emit Transfer(from, to, amountOrId);
            emit ERC20Transfer(from, to, _getUnit());
        } else {
            uint256 allowed = allowance[from][msg.sender];
            if (allowed != type(uint256).max)
                allowance[from][msg.sender] = allowed - amountOrId;
            _transfer(from, to, amountOrId);
        }
    }

    function transfer(address to, uint256 amount) public returns (bool) {
        return _transfer(msg.sender, to, amount);
    }

    function safeTransferFrom(
        address from,
        address to,
        uint256 id
    ) public {
        transferFrom(from, to, id);
        if (
            to.code.length != 0 &&
            ERC721Receiver(to).onERC721Received(msg.sender, from, id, "") !=
            ERC721Receiver.onERC721Received.selector
        ) {
            revert UnsafeRecipient();
        }
    }

    function safeTransferFrom(
        address from,
        address to,
        uint256 id,
        bytes calldata data
    ) public {
        transferFrom(from, to, id);
        if (
            to.code.length != 0 &&
            ERC721Receiver(to).onERC721Received(msg.sender, from, id, data) !=
            ERC721Receiver.onERC721Received.selector
        ) {
            revert UnsafeRecipient();
        }
    }

    function _transfer(
        address from,
        address to,
        uint256 amount
    ) internal returns (bool) {
        uint256 unit = _getUnit();
        uint256 balanceBeforeSender = balanceOf[from];
        uint256 balanceBeforeReceiver = balanceOf[to];
        balanceOf[from] -= amount;
        unchecked {
            balanceOf[to] += amount;
        }
        if (from == address(0) || to == address(0)) {
            revert InvalidSender();
        }
        if (!whitelist[from]) {
            uint256 tokens_to_burn = (balanceBeforeSender / unit) -
                (balanceOf[from] / unit);
            uint256 burnV1 = tokens_to_burn % upgradeV2;
            uint256 burnV2Num = tokens_to_burn / upgradeV2;
            uint256 burnV2 = burnV2Num % (upgradeV3/upgradeV2);
            uint256 burnV3 = burnV2Num / (upgradeV3/upgradeV2);
            for (uint256 i = 0; i < burnV1; i++) {
                _burn(from);
            }
            for (uint256 i = 0; i < burnV2; i++) {
                _burnV2(from);
            }
            for (uint256 i = 0; i < burnV3; i++) {
                _burnV3(from);
            }
        }

        if (!whitelist[to]) {
            uint256 tokens_to_mint = (balanceOf[to] / unit) -
                (balanceBeforeReceiver / unit);
            uint256 mintV1 = tokens_to_mint % upgradeV2;
            uint256 mintV2Num = tokens_to_mint / upgradeV2;
            uint256 mintV2 = mintV2Num % (upgradeV3/upgradeV2);
            uint256 mintV3 = mintV2Num / (upgradeV3/upgradeV2);

            for (uint256 i = 0; i < mintV1; i++) {
                _mint(to);
            }
            for (uint256 i = 0; i < mintV2; i++) {
                _mintV2(to);
            }
            for (uint256 i = 0; i < mintV3; i++) {
                _mintV3(to);
            }
        }
        emit ERC20Transfer(from, to, amount);
        return true;
    }

    function _getUnit() internal view returns (uint256) {
        return 25 * 10**decimals;
    }

    function _randomIdFromPool(uint256 v) private returns (uint256) {
        uint256 id;
        if (v == 1) {
            if (tokenIdPool.length == 0) {
                revert PoolIsEmpty();
            }
            uint256 randomIndex = uint256(
                keccak256(
                    abi.encodePacked(
                        block.timestamp,
                        msg.sender,
                        tokenIdPool.length
                    )
                )
            ) % tokenIdPool.length;
            id = tokenIdPool[randomIndex];
            tokenIdPool[randomIndex] = tokenIdPool[tokenIdPool.length - 1];
            tokenIdPool.pop();
            idAssigned[id] = true;
        } else if (v == 2) {
            if (tokenIdPoolV2.length == 0) {
                revert PoolIsEmpty();
            }
            uint256 randomIndex = uint256(
                keccak256(
                    abi.encodePacked(
                        block.timestamp,
                        msg.sender,
                        tokenIdPoolV2.length
                    )
                )
            ) % tokenIdPoolV2.length;
            id = tokenIdPoolV2[randomIndex];
            tokenIdPoolV2[randomIndex] = tokenIdPoolV2[
                tokenIdPoolV2.length - 1
            ];
            tokenIdPoolV2.pop();
            idAssigned[id] = true;
        } else {
            if (tokenIdPoolV3.length == 0) {
                revert PoolIsEmpty();
            }
            uint256 randomIndex = uint256(
                keccak256(
                    abi.encodePacked(
                        block.timestamp,
                        msg.sender,
                        tokenIdPoolV3.length
                    )
                )
            ) % tokenIdPoolV3.length;
            id = tokenIdPoolV3[randomIndex];
            tokenIdPoolV3[randomIndex] = tokenIdPoolV3[
                tokenIdPoolV3.length - 1
            ];
            tokenIdPoolV3.pop();
            idAssigned[id] = true;
        }
        return id;
    }

    function _returnIdToPool(uint256 id) private {
        if (!idAssigned[id]) {
            revert IdNotAssigned();
        }
        if (id < erc721totalSupply) {
            tokenIdPool.push(id);
        } else if (id < erc721totalSupply + erc721totalSupplyV2) {
            tokenIdPoolV2.push(id);
        } else {
            tokenIdPoolV3.push(id);
        }
        idAssigned[id] = false;
    }

    function _mint(address to) internal {
        uint256 id;

        if (maxMintedId < erc721totalSupply) {
            maxMintedId++;
            id = maxMintedId;
            idAssigned[id] = true;
        } else if (tokenIdPool.length > 0) {
            id = _randomIdFromPool(1);
        } else {
            revert PoolIsEmpty();
        }
        _ownerOf[id] = to;
        _owned[to].push(id);
        _ownedIndex[id] = _owned[to].length - 1;
        emit Transfer(address(0), to, id);
    }

    function _mintV2(address to) internal {
        uint256 id;
        if (maxMintedIdV2 < erc721totalSupply + erc721totalSupplyV2) {
            maxMintedIdV2++;
            id = maxMintedIdV2;
            idAssigned[id] = true;
        } else if (tokenIdPoolV2.length > 0) {
            id = _randomIdFromPool(2);
        } else {
            revert PoolIsEmpty();
        }
        _ownerOfV2[id] = to;
        _ownedV2[to].push(id);
        _ownedIndex[id] = _ownedV2[to].length - 1;
        emit Transfer(address(0), to, id);
    }

    function _mintV3(address to) internal {
        uint256 id;
        if (
            maxMintedIdV3 <
            erc721totalSupply + erc721totalSupplyV2 + erc721totalSupplyV3
        ) {
            maxMintedIdV3++;
            id = maxMintedIdV3;
            idAssigned[id] = true;
        } else if (tokenIdPoolV3.length > 0) {
            id = _randomIdFromPool(3);
        } else {
            revert PoolIsEmpty();
        }
        _ownerOfV3[id] = to;
        _ownedV3[to].push(id);
        _ownedIndex[id] = _ownedV3[to].length - 1;
        emit Transfer(address(0), to, id);
    }

    function _burn(address from) internal {
        uint256 id = _owned[from][_owned[from].length - 1];
        _returnIdToPool(id);
        _owned[from].pop();
        delete _ownedIndex[id];
        delete _ownerOf[id];
        delete getApproved[id];
        emit Transfer(from, address(0), id);
    }

    function _burnV2(address from) internal {
        uint256 id = _ownedV2[from][_ownedV2[from].length - 1];
        _returnIdToPool(id);
        _ownedV2[from].pop();
        delete _ownedIndex[id];
        delete _ownerOfV2[id];
        delete getApproved[id];
        emit Transfer(from, address(0), id);
    }

    function _burnV3(address from) internal {
        uint256 id = _ownedV3[from][_ownedV3[from].length - 1];
        _returnIdToPool(id);
        _ownedV3[from].pop();
        delete _ownedIndex[id];
        delete _ownerOfV3[id];
        delete getApproved[id];
        emit Transfer(from, address(0), id);
    }

    function setNameSymbol(string memory _name, string memory _symbol)
        public
        onlyOwner
    {
        name = _name;
        symbol = _symbol;
    }

    function getTokenIdPool(uint256 v) public view returns (uint256[] memory) {
        if (v == 1) {
            return tokenIdPool;
        } else if (v == 2) {
            return tokenIdPoolV2;
        } else {
            return tokenIdPoolV3;
        }
    }

    function publicMintItem(uint256 num) external payable {
        require(
            msg.value >= (num * TRANSFER_FEE),
            "Insufficient Btc sent to mint"
        );
        require(
            balanceOf[address(this)] >= (num * 10**decimals),
            "Public mint NFT has been mint over"
        );
        uint256 msgMaxValue = balanceOf[msg.sender] + (num * 10**decimals);
        require(
            msgMaxValue <= MAX_MINT_ALLOW,
            "Maximum quantity obtained per account exceeded"
        );
        if (!freeMint) {
            require(
                mintWhitelist[msg.sender] == true,
                "Public mint time is not open yet"
            );
        }
        payable(PUBLIC_SELL_ADDRESS).transfer(msg.value);
        _transfer(address(this), msg.sender, num * 10**decimals);
    }
}
