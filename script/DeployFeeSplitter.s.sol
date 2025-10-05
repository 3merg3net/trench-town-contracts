// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import {FeeSplitter} from "../src/FeeSplitter.sol";
import {TrenchFactory} from "../src/TrenchFactory.sol"; // adjust import if needed

contract DeployFeeSplitter is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address usersSink = vm.envAddress("USERS_SINK");           // temp: your own EOA or a placeholder contract
        address treasury  = vm.envAddress("PROTOCOL_TREASURY");    // protocol multisig/EOA
        address devWallet = vm.envAddress("DEV_WALLET");           // your EOA

        vm.startBroadcast(pk);

        FeeSplitter splitter = new FeeSplitter(
            usersSink,
            treasury,
            devWallet,
            5000,  // 50% users
            3500,  // 35% treasury
            1500   // 15% dev
        );

        // EXAMPLE: deploy factory and wire splitter (optional here if factory is already deployed)
        // TrenchFactory factory = new TrenchFactory(address(splitter), 0.01 ether);

        vm.stopBroadcast();

        console2.log("FeeSplitter:", address(splitter));
        // console2.log("Factory:", address(factory));
    }
}
