// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {TrenchToken} from "./TrenchToken.sol";
import {BondingVault} from "./BondingVault.sol";

contract TrenchFactory {
    event Launched(
        address indexed dev,
        address token,
        address vault,
        uint256 bondTarget
    );

    /// @notice Deploy a TrenchToken + BondingVault pair.
    /// @param name Token name
    /// @param symbol Token symbol
    /// @param devWallet Dev/creator wallet (receives initial supply)
    /// @param bondTargetETH ETH target for vault bonding (wei)
    function launch(
        string calldata name,
        string calldata symbol,
        address devWallet,
        uint256 bondTargetETH
    ) external returns (address token, address vault) {
        require(devWallet != address(0), "dev=0");
        require(bondTargetETH > 0, "target=0");

        // MVP: mint fixed supply to dev (e.g., 1B tokens)
        uint256 initialSupply = 1_000_000_000 ether;
        TrenchToken t = new TrenchToken(name, symbol, devWallet, initialSupply);

        // Create a vault owned by this factory, with the dev reference recorded
        BondingVault v = new BondingVault(address(this), devWallet, bondTargetETH);

        emit Launched(devWallet, address(t), address(v), bondTargetETH);
        return (address(t), address(v));
    }
}

