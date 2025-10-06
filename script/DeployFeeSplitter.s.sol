// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";

interface IFeeSplitterV3 {
    function setUnwrap(bool on) external;
}

contract DeployFeeSplitter is Script {
    function run() external {
        uint256 pk   = vm.envUint("PRIVATE_KEY");
        address dep  = vm.envAddress("DEPLOYER_WALLET");
        address fac  = vm.envAddress("FACTORY_WALLET");
        address nfpm = vm.envAddress("UNISWAP_V3_NFPM");
        address weth = vm.envAddress("WETH9");

        vm.startBroadcast(pk);
        address splitter = deploy(dep, fac, nfpm, weth);
        vm.stopBroadcast();

        console2.log("FeeSplitterV3:", splitter);
    }

    function deploy(address dep, address fac, address nfpm, address weth) internal returns (address splitter) {
        bytes memory bytecode = abi.encodePacked(
            type(FeeSplitterV3).creationCode,
            abi.encode(dep, fac, nfpm, weth)
        );
        assembly { splitter := create(0, add(bytecode, 0x20), mload(bytecode)) }
    }
}

contract FeeSplitterV3 {
    constructor(address,address,address,address) { revert("link library only"); }
}

