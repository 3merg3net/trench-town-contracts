// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title FeeSplitter
/// @notice Splits inbound ETH into three buckets on receipt:
///         - users/stakers pool (held in this contract until withdrawn to a Rewards/Vault address)
///         - protocol treasury
///         - developer wallet
/// @dev    Simple, ETH-only. Percentages are integer bps (e.g., 5000 = 50%).
contract FeeSplitter {
    error InvalidPercents();
    error ZeroAddress();

    event Split(uint256 amount, uint256 toUsers, uint256 toTreasury, uint256 toDev);
    event WithdrawUsers(address indexed to, uint256 amount);
    event UpdateRecipients(address usersSink, address treasury, address dev);

    /// @notice Where the "users/stakers" share will be sent when withdrawn
    address public usersSink;      // e.g., future RewardsDistributor or BondingVault
    address public protocolTreasury;
    address public devWallet;

    uint16 public immutable usersBps;     // e.g., 5000 (50%)
    uint16 public immutable treasuryBps;  // e.g., 3500 (35%)
    uint16 public immutable devBps;       // e.g., 1500 (15%)

    uint256 public usersAccrued; // retained until owner/role withdraws to usersSink

    address public owner;

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    constructor(
        address _usersSink,
        address _protocolTreasury,
        address _devWallet,
        uint16 _usersBps,
        uint16 _treasuryBps,
        uint16 _devBps
    ) {
        if (_usersSink == address(0) || _protocolTreasury == address(0) || _devWallet == address(0)) revert ZeroAddress();
        if (uint256(_usersBps) + _treasuryBps + _devBps != 10_000) revert InvalidPercents();

        owner = msg.sender;
        usersSink = _usersSink;
        protocolTreasury = _protocolTreasury;
        devWallet = _devWallet;
        usersBps = _usersBps;
        treasuryBps = _treasuryBps;
        devBps = _devBps;
    }

    /// @notice Split any inbound ETH by sending protocol/dev immediately and accruing users share.
    receive() external payable {
        _split(msg.value);
    }

    /// @notice Allows upstream contracts to forward ETH explicitly.
    function split() external payable {
        _split(msg.value);
    }

    function _split(uint256 amount) internal {
        if (amount == 0) return;

        uint256 toUsers = (amount * usersBps) / 10_000;
        uint256 toTreasury = (amount * treasuryBps) / 10_000;
        uint256 toDev = amount - toUsers - toTreasury;

        // Accrue users share here (so you can plug a Rewards contract later).
        usersAccrued += toUsers;

        // Push ETH to protocol + dev now (no state after effects).
        // Use call to avoid 2300 stipend issues.
        (bool okT, ) = protocolTreasury.call{value: toTreasury}("");
        require(okT, "treasury send failed");

        (bool okD, ) = devWallet.call{value: toDev}("");
        require(okD, "dev send failed");

        emit Split(amount, toUsers, toTreasury, toDev);
    }

    /// @notice Moves the accumulated users/stakers share to the sink (e.g., RewardsDistributor).
    function withdrawUsers() external onlyOwner {
        uint256 amt = usersAccrued;
        usersAccrued = 0;
        (bool ok, ) = usersSink.call{value: amt}("");
        require(ok, "usersSink send failed");
        emit WithdrawUsers(usersSink, amt);
    }

    /// @notice Update recipients if you ever rotate wallets/contracts.
    function updateRecipients(
        address _usersSink,
        address _protocolTreasury,
        address _devWallet
    ) external onlyOwner {
        if (_usersSink == address(0) || _protocolTreasury == address(0) || _devWallet == address(0)) revert ZeroAddress();
        usersSink = _usersSink;
        protocolTreasury = _protocolTreasury;
        devWallet = _devWallet;
        emit UpdateRecipients(_usersSink, _protocolTreasury, _devWallet);
    }

    /// @notice Simple ownership transfer if needed.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        owner = newOwner;
    }
}
