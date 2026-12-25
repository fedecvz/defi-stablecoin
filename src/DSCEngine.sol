// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {DecentralizedStableCoin} from "./DecentralizedStableCoin.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {OracleLib} from "./OracleLib.sol";

/**
 * @title DSCEngine
 * @author Federico Chavez
 * The system is designed to be as minimal as possible, and have the tokens maintain a 1 token == $1 peg.
 * This stablecoin has the following properties:
 * Exogenous Collateral (ETH & BTC)
 * Algorithmic Supply
 * Pegged to USD
 */

contract DSCEngine is ReentrancyGuard {
  using OracleLib for address;

  ///////////////
  //   ERRORS  //
  ///////////////
  error DSCEngine__NeedsMoreThanZero();
  error DSCEngine__TokenAddressesAndPriceFeedAddressesMustBeTheSameLength();
  error DSCEngine__NotAllowedToken();
  error DSCEngine__TransferFailed();

  ////////////////////
  // STATE VARABLES //
  ////////////////////
  mapping(address token => address priceFeed) private s_priceFeeds;
  mapping(address user => mapping(address token => uint256 amount)) private s_collateralDeposited;
  mapping(address user => uint256 amount) private s_allocatedDsc;
  DecentralizedStableCoin private immutable i_dsc;
  uint256 private constant dscPriceInUsd = 1e18; // $1
  uint256 private constant collateralizationRatio = 1; // ETH/DSC
  AggregatorV3Interface private s_priceFeed;

  /////////////
  // EVENTS //
  /////////////
  event CollateralDeposited(address indexed user, address indexed token, uint256 amount);

  ///////////////
  // MODIFIERS //
  ///////////////
  modifier moreThanZero(uint256 amount) {
    if (amount <= 0) {
      revert DSCEngine__NeedsMoreThanZero();
    }
    _;
  }

  modifier isAllowedToken(address token) {
    if (s_priceFeeds[token] == address(0)) {
      revert DSCEngine__NotAllowedToken();
    }
    _;
  }

  ///////////////
  // FUNCTIONS //
  ///////////////

  uint256 public constant MINIMUM_USD = 1 * 10 ** 18;

  constructor(address[] memory tokenAddresses, address[] memory priceFeedAddresses, address dscAddress) {
    if (tokenAddresses.length != priceFeedAddresses.length) {
      revert DSCEngine__TokenAddressesAndPriceFeedAddressesMustBeTheSameLength();
    }

    for (uint256 i = 0; i < tokenAddresses.length; i++) {
      s_priceFeeds[tokenAddresses[i]] = priceFeedAddresses[i];
    }

    i_dsc = DecentralizedStableCoin(dscAddress);
  }

  ////////////////////////
  // EXTERNAL FUNCTIONS //
  ////////////////////////

  function depositCollateralAndMintDsc() external {}
  /**
   * 
   * @param tokenCollateralAddress the address of the token 
   * @param amountCollateral amount of collateral to deposit
   * @notice this function will deposit collateral and mint DSC in one transaction
   */

  function depositCollateral(address tokenCollateralAddress, uint256 amountCollateral) external moreThanZero(amountCollateral) isAllowedToken(tokenCollateralAddress) nonReentrant {
    s_collateralDeposited[msg.sender][tokenCollateralAddress] += amountCollateral;
    emit CollateralDeposited(msg.sender, tokenCollateralAddress, amountCollateral);
    bool success = IERC20(tokenCollateralAddress).transferFrom(msg.sender, address(this), amountCollateral);
    if (!success) {
      revert DSCEngine__TransferFailed();
    }
  }

  function mintDsc(address tokenCollateralAddress, uint256 amountCollateral) external moreThanZero(amountCollateral) isAllowedToken(tokenCollateralAddress) nonReentrant {
  }

  function getDeposit(address depositant, address collateralToken) external view returns(uint256) {
    return s_collateralDeposited[depositant][collateralToken];
  }

  function redeemCollateralForDsc() external {}
  function redeemCollateral() external {}
  function burnDsc() external {}
  function liquidate() external {}
  function getHealthFactor() external view returns (uint256) {}
}