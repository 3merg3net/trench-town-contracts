// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title BondingVault (MVP)
/// @notice Collects ETH until a bond target is reached. No token logic yet.
contract BondingVault {
    address public immutable owner;        // factory (or deployer)
    address public immutable dev;          // dev address (for reference/analytics)
    uint256 public immutable bondTarget;   // in wei

    uint256 public totalETH;               // ETH collected so far
    bool    public bonded;                 // set true once target hit

    error NotOwner();
    error ZeroAddress();
    error NothingToWithdraw();

    event Bought(address indexed buyer, uint256 amount);
    event BondReached(uint256 totalETH);
    event Withdraw(address indexed to, uint256 amount);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(address _owner, address _dev, uint256 _bondTarget) {
        if (_owner == address(0) || _dev == address(0)) revert ZeroAddress();
        owner = _owner;
        dev = _dev;
        bondTarget = _bondTarget;
    }

    /// @notice Public buy function (payable). Treats sent ETH as contribution.
    function buy() external payable {
        _handleBuy(msg.sender, msg.value);
    }

    function _handleBuy(address payer, uint256 amount) internal {
        require(amount > 0, "no eth");
        totalETH += amount;
        emit Bought(payer, amount);

        if (!bonded && totalETH >= bondTarget) {
            bonded = true;
            emit BondReached(totalETH);
        }
    }

    /// @notice Allow plain ETH sends to be treated as buys.
    receive() external payable {
        _handleBuy(msg.sender, msg.value);
    }

    /// @notice Fallback forwards non-zero msg.value as a buy too.
    fallback() external payable {
        if (msg.value > 0) {
            _handleBuy(msg.sender, msg.value);
        }
    }

    /// @notice Owner can withdraw ETH (e.g., into a migration manager) once bonded.
    /// @dev    If you want to allow pre-bond withdrawals, drop the bonded check.
    function withdraw(address to, uint256 amount) external onlyOwner {
        require(bonded, "not bonded yet");
        if (to == address(0)) revert ZeroAddress();
        if (amount == 0) revert NothingToWithdraw();

        (bool ok, ) = to.call{value: amount}("");
        require(ok, "withdraw failed");
        emit Withdraw(to, amount);
    }
}
