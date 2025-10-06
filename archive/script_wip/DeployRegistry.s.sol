// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/MetadataRegistry.sol";

contract DeployRegistry is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);
        MetadataRegistry reg = new MetadataRegistry();
        console2.log("Registry deployed at:", address(reg));
        vm.stopBroadcast();
    }
}
