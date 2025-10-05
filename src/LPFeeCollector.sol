// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IPositionManagerCollect {
    function collect(
        address to,
        uint256 tokenId,
        uint128 amount0Max,
        uint128 amount1Max
    ) external returns (uint256 amount0, uint256 amount1);
}

/// @notice Simple collector to sweep fees from a set of NFT positions to given recipients.
contract LPFeeCollector {
    error NotOwner();

    address public owner;
    IPositionManagerCollect public immutable npm;

    struct Target {
        uint256 tokenId;
        address recipient;
    }

    constructor(address _npm) {
        owner = msg.sender;
        npm = IPositionManagerCollect(_npm);
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function sweep(Target[] calldata t) external {
        for (uint256 i = 0; i < t.length; i++) {
            npm.collect(t[i].recipient, t[i].tokenId, type(uint128).max, type(uint128).max);
        }
    }

    function transferOwnership(address n) external onlyOwner {
        owner = n;
    }
}
