// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {DecentralizedStableCoin} from "../../src/DecentralizedStableCoin.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";

contract DSCEngineTest is Test {
  DSCEngine public dscEngine;
  DecentralizedStableCoin private dsc;
  address public USER = makeAddr("USER");
  address tokenCollateralAddress;
  address priceFeedAddress = address(0x456);
  address[] private tokenAddresses;
  address[] private priceFeedAddresses;
  address dscAddress;

  function setUp() external {
    tokenCollateralAddress = address(new ERC20Mock());
    tokenAddresses.push(tokenCollateralAddress);
    priceFeedAddresses.push(priceFeedAddress);
    dsc = new DecentralizedStableCoin();
    dscEngine = new DSCEngine(
      tokenAddresses, priceFeedAddresses, address(dsc)
    );
  }
  
  function testDSCEngineRecordDepositWhenUserDepositsCollateral() public {
    uint256 amountCollateral = 10 ether;
    ERC20Mock(tokenCollateralAddress).mint(USER, amountCollateral);

    vm.startPrank(USER);
    ERC20Mock(tokenCollateralAddress).approve(address(dscEngine), amountCollateral);
    vm.expectEmit(true, true, false, true, address(dscEngine));
    emit DSCEngine.CollateralDeposited(USER, tokenCollateralAddress, amountCollateral);

    dscEngine.depositCollateral(tokenCollateralAddress, amountCollateral);
    uint256 depositAmount = dscEngine.getDeposit(USER, tokenCollateralAddress);
    vm.stopPrank();

    assert(depositAmount == amountCollateral);
  }

  function testDSCEngineRevertWhenDscToMintIsZero() public {
    vm.prank(USER);
    uint256 amountDscToMint = 0;
    vm.expectRevert(DSCEngine.DSCEngine__NeedsMoreThanZero.selector);
    dscEngine.mintDsc(amountDscToMint);
  }
}