// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";

interface IV3MigrationManager {
    function migrateFullRange1pct(uint256 tokensForLP, uint160 sqrtPriceX96) external;
}

interface IERC20 {
    function transfer(address to, uint256 amt) external returns (bool);
    function approve(address to, uint256 amt) external returns (bool);
}

contract MigrateV3 is Script {
    function run() external {
        uint256 pk     = vm.envUint("PRIVATE_KEY");
        address mgr    = vm.envAddress("V3_MIGRATION_MANAGER");
        address token  = vm.envAddress("TOKEN");
        uint256 tokenAmt = vm.envUint("TOKENS_FOR_LP");
        uint160 sqrtP  = uint160(vm.envUint("SQRT_PRICE_X96"));

        vm.startBroadcast(pk);

        // Approve token to manager (if manager pulls; or transfer to manager beforehand)
        IERC20(token).approve(mgr, tokenAmt);

        IV3MigrationManager(mgr).migrateFullRange1pct(tokenAmt, sqrtP);

        vm.stopBroadcast();
    }
}
