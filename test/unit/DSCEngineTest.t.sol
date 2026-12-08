// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";

contract DSCEngineTest is Test {
  DSCEngine public dscEngine;
  DecentralizedStableCoin private dsc;
  address public USER = makeAddr("USER");
  address tokenCollateralAddress = address(0x123);
  address priceFeedAddress = address(0x456);
  address[] private tokenAddresses;
  address[] private priceFeedAddresses;
  address dscAddress;

  function setUp() external {
    tokenAddresses.push(tokenCollateralAddress);
    priceFeedAddresses.push(priceFeedAddress);
    dsc = new DecentralizedStableCoin("DecentralizedStableCoin", "DSC");
    dscEngine = new DSCEngine(
      tokenAddresses, priceFeedAddresses, address(dsc)
    );
  }
  
  function testDSCEngineRecordDepositWhenUserDepositsCollateral() public {
    vm.prank(USER);
    uint256 amountCollateral = 10 ether;
    dscEngine.depositCollateral(tokenCollateralAddress, amountCollateral);
    uint256 depositAmount = dscEngine.getDeposit(USER, tokenCollateralAddress);

    assert(depositAmount == amountCollateral);
  }

  function testDSCEngineRevertWhenUserDepositsZeroCollateral() public {
    vm.prank(USER);
    uint256 amountCollateral = 0 ether;
    vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
    dscEngine.mintDsc(tokenCollateralAddress, amountCollateral);
  }
}