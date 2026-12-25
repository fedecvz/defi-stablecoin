// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {MockV3Aggregator} from "@chainlink/contracts/src/v0.8/shared/mocks/MockV3Aggregator.sol";

contract DSCEngineTest is Test {
  DSCEngine public dscEngine;
  DecentralizedStableCoin private dsc;
  address public USER = makeAddr("USER");
  address mockedEthCollateralAddress;
  uint8 private constant FEED_DECIMALS = 8;
  int256 private constant ETH_USD_PRICE = 2000e8; // $2,000
  address mockedBtcCollateralAddress;
  uint8 private constant BTC_FEED_DECIMALS = 8;
  int256 private constant BTC_USD_PRICE = 90_000e8; // $90,000
  address priceFeedEthAddress = address(new MockV3Aggregator(FEED_DECIMALS, ETH_USD_PRICE));
  address[] private tokenAddresses;
  address[] private priceFeedAddresses;
  address dscAddress;

  function setUp() external {
    mockedEthCollateralAddress = address(new ERC20Mock());
    tokenAddresses.push(mockedEthCollateralAddress);
    priceFeedAddresses.push(priceFeedEthAddress);
    dsc = new DecentralizedStableCoin();
    dscEngine = new DSCEngine(
      tokenAddresses, priceFeedAddresses, address(dsc)
    );
  }
  
  function testDSCEngineRecordDepositWhenUserDepositsCollateral() public {
    uint256 amountCollateral = 10 ether;
    ERC20Mock(mockedEthCollateralAddress).mint(USER, amountCollateral);

    vm.startPrank(USER);
    ERC20Mock(mockedEthCollateralAddress).approve(address(dscEngine), amountCollateral);
    vm.expectEmit(true, true, false, true, address(dscEngine));
    emit DSCEngine.CollateralDeposited(USER, mockedEthCollateralAddress, amountCollateral);

    dscEngine.depositCollateral(mockedEthCollateralAddress, amountCollateral);
    uint256 depositAmount = dscEngine.getDeposit(USER, mockedEthCollateralAddress);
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

    uint256 collateralUsdValue = dscEngine._getUsdValue(mockedEthCollateralAddress, collateralAmount);
    assertEq(collateralUsdValue, expectedCollateralUsdValue);
  }

  function testReturnsTotalCollateralValueInUsd() public {

  }
}