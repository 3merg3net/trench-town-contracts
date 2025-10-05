// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IUniswapV3Factory {
    function getPool(address tokenA, address tokenB, uint24 fee) external view returns (address);
    function createPool(address tokenA, address tokenB, uint24 fee) external returns (address);
}

interface IUniswapV3Pool {
    function initialize(uint160 sqrtPriceX96) external;
}

interface IERC20 {
    function approve(address, uint256) external returns (bool);
    function balanceOf(address) external view returns (uint256);
}

interface INonfungiblePositionManager {
    struct MintParams {
        address token0;
        address token1;
        uint24 fee;
        int24 tickLower;
        int24 tickUpper;
        uint256 amount0Desired;
        uint256 amount1Desired;
        uint256 amount0Min;
        uint256 amount1Min;
        address recipient;
        uint256 deadline;
    }
    function mint(MintParams calldata params)
        external payable
        returns (uint256 tokenId, uint128 liquidity, uint256 amount0, uint256 amount1);

    struct CollectParams {
        uint256 tokenId;
        address recipient;
        uint128 amount0Max;
        uint128 amount1Max;
    }
    function collect(CollectParams calldata params) external payable returns (uint256 amount0, uint256 amount1);
}

contract V3MigrationManager {
    error ZeroAddress();
    error NotOwner();
    error PoolInitFailed();

    event PoolReady(address pool);
    event MintedLP(address indexed recipient, uint256 tokenId, uint128 liquidity, uint256 amt0, uint256 amt1);

    address public immutable WETH;
    address public immutable TOKEN;
    IUniswapV3Factory public immutable factory;
    INonfungiblePositionManager public immutable positionManager;

    // Access control kept simple for MVP
    address public owner;

    // Uniswap v3 constants
    uint24 public constant FEE_1P = 10_000;                // 1.00%
    int24  public constant FULL_LOW  = -887220;            // full-range ticks
    int24  public constant FULL_HIGH =  887220;

    constructor(address _weth, address _token, address _factory, address _npm) {
        if (_weth == address(0) || _token == address(0) || _factory == address(0) || _npm == address(0)) revert ZeroAddress();
        WETH = _weth;
        TOKEN = _token;
        factory = IUniswapV3Factory(_factory);
        positionManager = INonfungiblePositionManager(_npm);
        owner = msg.sender;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        owner = newOwner;
    }

    /// @notice Ensure pool exists and initialized at given sqrtPriceX96.
    function _ensurePool(uint160 sqrtPriceX96) internal returns (address pool, address token0, address token1) {
        (token0, token1) = WETH < TOKEN ? (WETH, TOKEN) : (TOKEN, WETH);
        pool = factory.getPool(token0, token1, FEE_1P);
        if (pool == address(0)) {
            pool = factory.createPool(token0, token1, FEE_1P);
            IUniswapV3Pool(pool).initialize(sqrtPriceX96);
            emit PoolReady(pool);
        }
    }

    /// @dev Approves positionManager to pull both tokens up to 'amt'.
    function _approveBoth(uint256 amtToken, uint256 amtWeth) internal {
        IERC20(TOKEN).approve(address(positionManager), amtToken);
        IERC20(WETH).approve(address(positionManager), amtWeth);
    }

    /// @notice Mints a full-range v3 position for recipient with desired amounts.
    function _mintFullRange(
        address token0,
        address token1,
        uint256 amtToken,
        uint256 amtWeth,
        address recipient
    ) internal returns (uint256 tokenId) {
        INonfungiblePositionManager.MintParams memory p = INonfungiblePositionManager.MintParams({
            token0: token0,
            token1: token1,
            fee: FEE_1P,
            tickLower: FULL_LOW,
            tickUpper: FULL_HIGH,
            amount0Desired: token0 == WETH ? amtWeth : amtToken,
            amount1Desired: token0 == WETH ? amtToken : amtWeth,
            amount0Min: 0,
            amount1Min: 0,
            recipient: recipient,
            deadline: block.timestamp + 900
        });

        (uint256 id, uint128 liq, uint256 a0, uint256 a1) = positionManager.mint(p);
        emit MintedLP(recipient, id, liq, a0, a1);
        return id;
    }

    /// @notice Primary entry: migrate post-bond liquidity into v3 1% pool and mint:
    ///         - locked safety LP (majority)
    ///         - dev LP (~5%)
    ///         - platform LP (~5%)
    /// Caller must have deposited/approved TOKEN/WETH to this contract beforehand.
    /// @param sqrtPriceX96 initial sqrt price for pool (pass from your book's final price)
    function migrateAndSeed(
        uint160 sqrtPriceX96,
        // split amounts (already computed by your bonding vault logic)
        uint256 lockedToken,  uint256 lockedWeth,
        uint256 devToken,     uint256 devWeth,
        uint256 protoToken,   uint256 protoWeth,
        // recipients
        address safetyLocker,
        address devRecipient,       // could be DevLPVesting contract
        address platformRecipient   // protocol multisig
    ) external onlyOwner returns (address pool) {
        if (safetyLocker == address(0) || devRecipient == address(0) || platformRecipient == address(0)) revert ZeroAddress();

        address token0; address token1;
        (pool, token0, token1) = _ensurePool(sqrtPriceX96);
        if (pool == address(0)) revert PoolInitFailed();

        _approveBoth(lockedToken + devToken + protoToken, lockedWeth + devWeth + protoWeth);

        // Mint the three positions (full-range)
        _mintFullRange(token0, token1, lockedToken,  lockedWeth,  safetyLocker);
        _mintFullRange(token0, token1, devToken,     devWeth,     devRecipient);
        _mintFullRange(token0, token1, protoToken,   protoWeth,   platformRecipient);
    }
}
