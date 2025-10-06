// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IERC20 {
    function approve(address, uint256) external returns (bool);
}

interface INonfungiblePositionManager {
    struct MintParams {
        address token0;
        address token1;
        uint24  fee;
        int24   tickLower;
        int24   tickUpper;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        address recipient;   // <— FeeSplitterV3 should be recipient/owner
        uint256 deadline;
    }

    function factory() external view returns (address);
    function WETH9()  external view returns (address);
    function createAndInitializePoolIfNecessary(
        address token0, address token1, uint24 fee, uint160 sqrtPriceX96
    ) external payable returns (address pool);

    function mint(MintParams calldata params)
        external
        payable
        returns (uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1);
}

interface IUniswapV3Factory {
    function feeAmountTickSpacing(uint24 fee) external view returns (int24);
}

/// @title V3MigrationManager
/// @notice Mints a full-range 1% tier LP position and sets the recipient to your FeeSplitterV3.
///         Send ETH + approve tokens to this contract, then call `migrateFullRange1pct`.
contract V3MigrationManager {
    address public immutable token;          // your project token
    INonfungiblePositionManager public immutable nfpm;
    IUniswapV3Factory public immutable v3Factory;
    address public immutable WETH9;
    address public immutable feeSplitter;    // FeeSplitterV3 recipient/owner of the NFT
    address public immutable teamWallet;

    bool public migrated;

    event Migrated(
        uint256 tokenId,
        uint128 liquidity,
        uint256 used0,
        uint256 used1,
        address pool,
        uint256 leftoverETH
    );

    modifier onlyTeam() {
        require(msg.sender == teamWallet, "!team");
        _;
    }

    constructor(address _token, address _nfpm, address _feeSplitter, address _teamWallet) {
        require(
            _token != address(0) &&
            _nfpm != address(0) &&
            _feeSplitter != address(0) &&
            _teamWallet != address(0),
            "zero"
        );
        token       = _token;
        nfpm        = INonfungiblePositionManager(_nfpm);
        v3Factory   = IUniswapV3Factory(nfpm.factory());
        WETH9       = nfpm.WETH9();
        feeSplitter = _feeSplitter;
        teamWallet  = _teamWallet;
    }

    receive() external payable {}

    /// @notice Approve this contract for `token` before calling. Also send ETH along (from vault/treasury).
    /// @param tokensForLP   token amount to deposit into LP
    /// @param sqrtPriceX96  initial price (token1/token0) in Q96 sqrt format
    function migrateFullRange1pct(uint256 tokensForLP, uint160 sqrtPriceX96) external onlyTeam {
        require(!migrated, "done");
        migrated = true;

        // Sort token0/token1 by address
        (address t0, address t1) = token < WETH9 ? (token, WETH9) : (WETH9, token);

        // Create/initialize pool at 1% tier (10000)
        address pool = nfpm.createAndInitializePoolIfNecessary(t0, t1, 10000, sqrtPriceX96);

        // Full-range ticks for chosen fee tier
        int24 spacing = v3Factory.feeAmountTickSpacing(10000);
        int24 minTick = ((-887272) / spacing) * spacing;
        int24 maxTick = (( 887272) / spacing) * spacing;

        // Approvals for ERC20 leg
        if (t0 == token) {
            require(IERC20(token).approve(address(nfpm), tokensForLP), "approve t0");
        } else {
            require(IERC20(token).approve(address(nfpm), tokensForLP), "approve t1");
        }

        // ETH we hold becomes amount for the WETH side
        uint256 ethForLP = address(this).balance;
        uint256 amount0Desired;
        uint256 amount1Desired;

        if (t0 == WETH9) {
            // token1 == token
            amount0Desired = ethForLP;       // WETH
            amount1Desired = tokensForLP;    // TOKEN
        } else {
            amount0Desired = tokensForLP;    // TOKEN
            amount1Desired = ethForLP;       // WETH
        }

        (uint256 tokenId, uint128 liq, uint256 used0, uint256 used1) =
            nfpm.mint{value: ethForLP}(
                INonfungiblePositionManager.MintParams({
                    token0: t0,
                    token1: t1,
                    fee: 10000,                    // 1% tier
                    tickLower: minTick,
                    tickUpper: maxTick,
                    amount0Desired: amount0Desired,
                    amount1Desired: amount1Desired,
                    amount0Min: 0,
                    amount1Min: 0,
                    recipient: feeSplitter,        // << FeeSplitterV3 owns the NFT
                    deadline: block.timestamp
                })
            );

        // Any dust ETH left in this contract goes to team wallet
        uint256 leftoverETH = address(this).balance;
        if (leftoverETH > 0) {
            (bool ok, ) = payable(teamWallet).call{value: leftoverETH}("");
            require(ok, "team eth fail");
        }

        emit Migrated(tokenId, liq, used0, used1, pool, leftoverETH);
    }
}
