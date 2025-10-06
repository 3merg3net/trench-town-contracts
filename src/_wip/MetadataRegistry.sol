// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title MetadataRegistry - stores token => metadata URI (e.g., ipfs://CID)
contract MetadataRegistry {
    address public owner;
    mapping(address => string) public uriOf; // token => metadataURI

    event MetadataSet(address indexed token, string uri);
    event OwnerChanged(address indexed oldOwner, address indexed newOwner);

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    constructor() {
        owner = msg.sender;
        emit OwnerChanged(address(0), msg.sender);
    }

    function setMetadata(address token, string calldata uri) external onlyOwner {
        uriOf[token] = uri;
        emit MetadataSet(token, uri);
    }

    function transferOwnership(address newOwner) external onlyOwner {
        emit OwnerChanged(owner, newOwner);
        owner = newOwner;
    }
}
