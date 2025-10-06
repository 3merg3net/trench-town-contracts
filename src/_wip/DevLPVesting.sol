// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface INonfungiblePositionManagerLike {
    function safeTransferFrom(address from, address to, uint256 tokenId) external;
    function collect(
        address to,
        uint256 tokenId,
        uint128 amount0Max,
        uint128 amount1Max
    ) external returns (uint256 amount0, uint256 amount1);
    function decreaseLiquidity(
        uint256 tokenId,
        uint128 liquidity,
        uint256 amount0Min,
        uint256 amount1Min,
        uint256 deadline
    ) external returns (uint256 amount0, uint256 amount1);
    function burn(uint256 tokenId) external;
}

/// @notice Holds one v3 LP NFT for the dev; fees can be collected, principal is locked until unlockTime.
contract DevLPVesting {
    error NotOwner();
    error NotBeneficiary();
    error Locked();

    address public owner;
    address public beneficiary; // dev
    INonfungiblePositionManagerLike public immutable npm;
    uint256 public tokenId;
    uint64  public unlockTime;

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }
    modifier onlyBeneficiary() {
        if (msg.sender != beneficiary) revert NotBeneficiary();
        _;
    }

    constructor(address _npm, address _beneficiary, uint64 _unlockTime) {
        owner = msg.sender;
        npm = INonfungiblePositionManagerLike(_npm);
        beneficiary = _beneficiary;
        unlockTime = _unlockTime;
    }

    function setToken(uint256 _tokenId) external onlyOwner {
        tokenId = _tokenId;
    }

    /// @notice Dev can collect fees to their wallet anytime.
    function collectFees() external onlyBeneficiary {
        npm.collect(beneficiary, tokenId, type(uint128).max, type(uint128).max);
    }

    /// @notice Owner can update beneficiary if needed.
    function setBeneficiary(address b) external onlyOwner {
        beneficiary = b;
    }

    /// @notice After unlock, owner can transfer the NFT out (or allow decrease/burn ops).
    function transferOut(address to) external onlyOwner {
        if (block.timestamp < unlockTime) revert Locked();
        npm.safeTransferFrom(address(this), to, tokenId);
    }

    // Optional: gate decrease/burn proxies if you ever want them here.
}
