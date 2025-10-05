// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title BondingVault (MVP)
/// @notice Collects ETH until a bond target is reached. No token logic yet.
contract BondingVault {
    address public immutable owner;        // factory
    address public immutable dev;          // dev (deployer) for reference
    uint256 public immutable bondTarget;   // in wei

    uint256 public totalETH;               // ETH collected
    bool    public bonded;                 // set true once target hit

    event Bought(address indexed buyer, uint256 amount);
    event BondReached(uint256 totalETH);

    error NotOwner();
    error AlreadyBonded();
    error BondNotReached();

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(address _owner, address _dev, uint256 _bondTarget) {
        owner = _owner;
        dev = _dev;
        bondTarget = _bondTarget;
    }

    /// @notice Public entry for users to contribute ETH pre-bond.
    function buy() external payable {
        _handleBuy(msg.sender, msg.value);
    }

    /// @dev Internal buy handler so both `buy()` and `receive()` forward value correctly.
    function _handleBuy(address buyer, uint256 amount) internal {
        if (bonded) revert AlreadyBonded();
        require(amount > 0, "ZERO");

        totalETH += amount;
        emit Bought(buyer, amount);

        if (totalETH >= bondTarget && !bonded) {
            bonded = true;
            emit BondReached(totalETH);
        }
    }

    /// @notice View: has the bond target been reached?
    function isBondReached() external view returns (bool) {
        return bonded;
    }

    /// @notice Owner (factory) can pull ETH later (e.g., to a migrator) — MVP only
    function pullETH(address to, uint256 amount) external onlyOwner {
        require(amount <= address(this).balance, "BAL");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "XFER");
    }

    /// @notice Allow plain ETH sends to be treated as buys.
    receive() external payable {
        _handleBuy(msg.sender, msg.value);
    }

    /// @notice Fallback forwards any non-empty call data + ETH as a buy too (optional).
    fallback() external payable {
        if (msg.value > 0) {
            _handleBuy(msg.sender, msg.value);
        }
    }
}
