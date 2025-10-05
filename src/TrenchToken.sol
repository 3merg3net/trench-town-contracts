// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

contract TrenchToken is ERC20 {
    address public dev;

    constructor(
        string memory name_,
        string memory symbol_,
        address dev_,
        uint256 supply_
    ) ERC20(name_, symbol_) {
        dev = dev_;
        _mint(dev_, supply_);
    }
}
