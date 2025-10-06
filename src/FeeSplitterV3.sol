// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @notice Minimal interfaces
interface INonfungiblePositionManager {
    struct CollectParams {
        uint256 tokenId;
        address recipient;
        uint128 amount0Max;
        uint128 amount1Max;
    }
    function ownerOf(uint256 tokenId) external view returns (address);
    function collect(CollectParams calldata params)
        external
        payable
        returns (uint256 amount0, uint256 amount1);
    function approve(address to, uint256 tokenId) external;
}

interface IERC20 {
    function transfer(address to, uint256 value) external returns (bool);
}

interface IWETH9 {
    function deposit() external payable;
    function withdraw(uint256) external;
}

/// @title FeeSplitterV3
/// @notice Holds a Uniswap V3 position NFT, collects fees, and splits them 50/50
///         between deployerWallet and factoryWallet. WETH can be auto-unwrapped to ETH.
contract FeeSplitterV3 {
    address public immutable deployerWallet;
    address public immutable factoryWallet;
    INonfungiblePositionManager public immutable nfpm;
    address public immutable WETH9;

    bool public unwrapWETH = true; // default on

    event Collected(uint256 tokenId, uint256 amt0, uint256 amt1);
    event Split(address indexed token, uint256 toDeployer, uint256 toFactory);
    event UnwrapToggled(bool on);

    constructor(address _deployerWallet, address _factoryWallet, address _nfpm, address _weth9) {
        require(
            _deployerWallet != address(0) &&
            _factoryWallet != address(0) &&
            _nfpm != address(0) &&
            _weth9 != address(0),
            "zero"
        );
        deployerWallet = _deployerWallet;
        factoryWallet  = _factoryWallet;
        nfpm           = INonfungiblePositionManager(_nfpm);
        WETH9          = _weth9;
    }

    receive() external payable {}

    /// @notice Only the deployer can flip the unwrap flag
    function setUnwrap(bool on) external {
        require(msg.sender == deployerWallet, "!auth");
        unwrapWETH = on;
        emit UnwrapToggled(on);
    }

    /// @notice Collect all fees from the given NFT and split token0/token1 50/50.
    /// @dev     The NFT must be owned by this contract (recipient was set to this in mint).
    function collectAndSplit(uint256 tokenId, address token0, address token1) external {
        require(nfpm.ownerOf(tokenId) == address(this), "not owner");

        (uint256 amt0, uint256 amt1) = nfpm.collect(
            INonfungiblePositionManager.CollectParams({
                tokenId: tokenId,
                recipient: address(this),
                amount0Max: type(uint128).max,
                amount1Max: type(uint128).max
            })
        );

        emit Collected(tokenId, amt0, amt1);

        _splitToken(token0, amt0);
        _splitToken(token1, amt1);
    }

    function _splitToken(address token, uint256 amount) internal {
        if (amount == 0) return;

        if (token == WETH9 && unwrapWETH) {
            IWETH9(WETH9).withdraw(amount);
            uint256 half = amount / 2;

            (bool ok1, ) = payable(deployerWallet).call{value: half}("");
            require(ok1, "eth->dep");
            (bool ok2, ) = payable(factoryWallet).call{value: amount - half}("");
            require(ok2, "eth->fac");

            emit Split(address(0), half, amount - half);
        } else {
            uint256 half = amount / 2;
            require(IERC20(token).transfer(deployerWallet, half), "t->dep");
            require(IERC20(token).transfer(factoryWallet, amount - half), "t->fac");
            emit Split(token, half, amount - half);
        }
    }
}
