// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {V3MigrationManager} from "../src/V3MigrationManager.sol";
import {DevLPVesting} from "../src/DevLPVesting.sol";

contract DeployV3 is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address WETH  = vm.envAddress("WETH");
        address TOKEN = vm.envAddress("TOKEN"); // For TRENCH genesis, or pass per-token flow
        address UNI_FACTORY = vm.envAddress("UNI_V3_FACTORY");
        address NPM         = vm.envAddress("UNI_V3_NPM");
        address DEV_BENEF   = vm.envAddress("DEV_BENEFICIARY");

        uint64 VEST_END = uint64(block.timestamp + 90 days); // example

        vm.startBroadcast(pk);
        V3MigrationManager mgr = new V3MigrationManager(WETH, TOKEN, UNI_FACTORY, NPM);
        DevLPVesting vest = new DevLPVesting(NPM, DEV_BENEF, VEST_END);
        vm.stopBroadcast();

        console2.log("V3MigrationManager:", address(mgr));
        console2.log("DevLPVesting:", address(vest));
    }
}
