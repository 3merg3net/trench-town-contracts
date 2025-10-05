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

    /// @notice Deploys a TrenchToken + BondingVault pair.
    /// @param name Token name
    /// @param symbol Token symbol
    /// @param devWallet Dev address to receive initial supply
    /// @param bondTargetETH Bond target in wei
    function launch(
        string memory name,
        string memory symbol,
        address devWallet,
        uint256 bondTargetETH
    ) external returns (address token, address vault) {
        // MVP: mint a fixed supply to the dev (e.g., 1e9 * 1e18 = 1B tokens)
        uint256 initialSupply = 1_000_000_000 ether;
        TrenchToken t = new TrenchToken(name, symbol, devWallet, initialSupply);

        // Create a vault owned by this factory, for this dev
        BondingVault v = new BondingVault(address(this), devWallet, bondTargetETH);

        emit Launched(devWallet, address(t), address(v), bondTargetETH);
        return (address(t), address(v));
    }
}
