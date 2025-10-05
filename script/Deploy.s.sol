// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/TrenchFactory.sol";

contract Deploy is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        TrenchFactory factory = new TrenchFactory();
        console2.log("Factory deployed at:", address(factory));

        vm.stopBroadcast();
    }
}
