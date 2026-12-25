// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {WBTCMock} from "../mocks/WBTCMock.sol";
import {MockV3Aggregator} from "@chainlink/contracts/src/v0.8/shared/mocks/MockV3Aggregator.sol";

contract DSCEngineTest is Test {
  DSCEngine public dscEngine;
  DecentralizedStableCoin private dsc;
  address public USER = makeAddr("USER");
  address mockedWethCollateralAddress;
  uint8 private constant WETH_FEED_DECIMALS = 8;
  int256 private constant WETH_USD_PRICE = 2000e8; // $2,000
  address mockedWbtcCollateralAddress;
  uint8 private constant WBTC_FEED_DECIMALS = 8;
  int256 private constant WBTC_USD_PRICE = 40_000e8; // $40,000
  address priceFeedWethAddress = address(new MockV3Aggregator(WETH_FEED_DECIMALS, WETH_USD_PRICE));
  address priceFeedWbtcAddress = address(new MockV3Aggregator(WBTC_FEED_DECIMALS, WBTC_USD_PRICE));
  address[] private tokenAddresses;
  address[] private priceFeedAddresses;
  address dscAddress;

  function setUp() external {
    mockedWethCollateralAddress = address(new ERC20Mock());
    mockedWbtcCollateralAddress = address(new WBTCMock());
    tokenAddresses = [mockedWethCollateralAddress, mockedWbtcCollateralAddress];
    priceFeedAddresses = [priceFeedWethAddress, priceFeedWbtcAddress];
    dsc = new DecentralizedStableCoin();
    dscEngine = new DSCEngine(
      tokenAddresses, priceFeedAddresses, address(dsc)
    );
  }
  
  function testDSCEngineRecordDepositWhenUserDepositsCollateral() public {
    uint256 amountCollateral = 10 ether;
    ERC20Mock(mockedWethCollateralAddress).mint(USER, amountCollateral);

    vm.startPrank(USER);
    ERC20Mock(mockedWethCollateralAddress).approve(address(dscEngine), amountCollateral);
    vm.expectEmit(true, true, false, true, address(dscEngine));
    emit DSCEngine.CollateralDeposited(USER, mockedWethCollateralAddress, amountCollateral);

    dscEngine.depositCollateral(mockedWethCollateralAddress, amountCollateral);
    uint256 depositAmount = dscEngine.getDeposit(USER, mockedWethCollateralAddress);
    vm.stopPrank();

    assert(depositAmount == amountCollateral);
  }

  function testDSCEngineRevertWhenDscToMintIsZero() public {
    vm.prank(USER);
    uint256 amountDscToMint = 0;
    vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
    dscEngine.mintDsc(amountDscToMint);
  }

  function testGetUsdValueOfCollateralToken() public {
    uint256 collateralAmount = 10 ether;
    uint256 expectedCollateralUsdValue = 20_000e18; // 10 ETH * $2,000

    uint256 collateralUsdValue = dscEngine._getUsdValue(mockedWethCollateralAddress, collateralAmount);
    assertEq(collateralUsdValue, expectedCollateralUsdValue);
  }

  function testReturnsTotalCollateralValueInUsd() public {
    uint256 wethAmountCollateral = 5 ether;
    uint256 wbtcAmountCollateral = 2e8; // 2 WBTC (8 decimals)
    uint256 wethUsdValueCollateral = 10_000e18; // 5 WETH * $2,000
    uint256 wbtcUsdValueCollateral = 80_000e18; // 2 WBTC * $40,000
    uint256 expectedTotalCollateralUsd = wethUsdValueCollateral + wbtcUsdValueCollateral;

    ERC20Mock(mockedWethCollateralAddress).mint(USER, wethAmountCollateral);
    WBTCMock(mockedWbtcCollateralAddress).mint(USER, wbtcAmountCollateral);

    vm.startPrank(USER);
    ERC20Mock(mockedWethCollateralAddress).approve(address(dscEngine), wethAmountCollateral);
    WBTCMock(mockedWbtcCollateralAddress).approve(address(dscEngine), wbtcAmountCollateral);

    dscEngine.depositCollateral(mockedWethCollateralAddress, wethAmountCollateral);
    dscEngine.depositCollateral(mockedWbtcCollateralAddress, wbtcAmountCollateral);
    vm.stopPrank();

    uint256 totalCollateralUsd = dscEngine.getAccountCollateralValue(USER);

    assertEq(totalCollateralUsd, expectedTotalCollateralUsd);
  }
}