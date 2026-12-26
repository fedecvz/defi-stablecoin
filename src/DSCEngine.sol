// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {console} from "forge-std/Script.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import {DecentralizedStableCoin} from "./DecentralizedStableCoin.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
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
  using OracleLib for AggregatorV3Interface;

  ///////////////
  //   ERRORS  //
  ///////////////
  error DSCEngine__NeedsMoreThanZero();
  error DSCEngine__TokenAddressesAndPriceFeedAddressesMustBeTheSameLength();
  error DSCEngine__NotAllowedToken();
  error DSCEngine__TransferFailed();
  error DSCEngine__MintFailed();
  error DSCEngine__BreaksHealthFactor(uint256 healthFactor);

  ////////////////////
  // STATE VARABLES //
  ////////////////////
  uint256 private constant ADDITIONAL_FEED_PRECISION = 1e10;
  uint256 private constant PRECISION = 1e18;
  uint256 private constant MIN_HEALTH_FACTOR = 1e18;
  uint256 private constant LIQUIDATION_THRESHOLD = 50; // 200% overcollaterilized
  uint256 private constant LIQUIDATION_PRECISION = 100;
  mapping(address token => address priceFeed) private s_priceFeeds;
  mapping(address user => mapping(address token => uint256 amount)) private s_collateralDeposited;
  mapping(address user => uint256 totalDscMinted) private s_DSCMinted;
  address[] private s_collateralTokens;
  AggregatorV3Interface private s_priceFeed;
  DecentralizedStableCoin private immutable i_dsc;

  /////////////
  // EVENTS //
  ////////////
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

  constructor(address[] memory tokenAddresses, address[] memory priceFeedAddresses, address dscAddress) {
    if (tokenAddresses.length != priceFeedAddresses.length) {
      revert DSCEngine__TokenAddressesAndPriceFeedAddressesMustBeTheSameLength();
    }

    for (uint256 i = 0; i < tokenAddresses.length; i++) {
      s_priceFeeds[tokenAddresses[i]] = priceFeedAddresses[i];
      s_collateralTokens.push(tokenAddresses[i]);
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
  /**
   * 
   * @notice follows CEI
   * @param amountDscToMint the amount of descentralized stablecoin to mint
   * @notice they must have more collateral value than the minimun threshold
   */
  function mintDsc(uint256 amountDscToMint) external moreThanZero(amountDscToMint) nonReentrant {
    s_DSCMinted[msg.sender] += amountDscToMint;
    _revertIfHealthFactorIsBroken(msg.sender);
    bool minted = i_dsc.mint(msg.sender, amountDscToMint);

    if (minted != true) {
      revert DSCEngine__MintFailed();
    }
  }

  function getDeposit(address depositant, address collateralToken) external view returns(uint256) {
    return s_collateralDeposited[depositant][collateralToken];
  }

  function redeemCollateralForDsc() external {}
  function redeemCollateral() external {}
  function burnDsc() external {}
  function liquidate() external {}
  function getHealthFactor() external view returns (uint256) {}

  ///////////////////////////////////////
  // PRIVATE & INTERNAL VIEW FUNCTIONS //
  ///////////////////////////////////////
  /**
   * 
   * @notice Returns how close to liquidation a user is
   * If a user goes below 1, then they can get liquidated
   */
  function _healthFactor(address user) private view returns (uint256) {
    (uint256 totalDscMinted, uint256 collateralValueInUsd) = _getAccountInformation(user);
    return _calculateHealthFactor(totalDscMinted, collateralValueInUsd);
  }

  function _revertIfHealthFactorIsBroken(address user) internal view {
      uint256 userHealthFactor = _healthFactor(user);
      if (userHealthFactor < MIN_HEALTH_FACTOR) {
          revert DSCEngine__BreaksHealthFactor(userHealthFactor);
      }
  }

  function _getAccountInformation(address user) private view returns (uint256 totalDscMinted, uint256 collateralValueInUsd) {
    totalDscMinted = s_DSCMinted[user];
    collateralValueInUsd = getAccountCollateralValue(user);
  }

  function _calculateHealthFactor(uint256 totalDscMinted, uint256 collateralValueInUsd) internal pure returns (uint256) {
    if (totalDscMinted == 0) return type(uint256).max;
    uint256 collateralAdjustedForThreshold = (collateralValueInUsd * LIQUIDATION_THRESHOLD) / LIQUIDATION_PRECISION;
    return (collateralAdjustedForThreshold * PRECISION) / totalDscMinted;
  }

  //////////////////////////////////////
  // PUBLIC & EXTERNAL VIEW FUNCTIONS //
  //////////////////////////////////////

  function getAccountCollateralValue(address user) public view returns(uint256 totalCollateralValueInUsd) {
    for (uint256 index = 0; index < s_collateralTokens.length; index++) {
      address token = s_collateralTokens[index];
      uint256 amount = s_collateralDeposited[user][token];
      totalCollateralValueInUsd += _getUsdValue(token, amount);
    }
    return totalCollateralValueInUsd;
  }

  function _getUsdValue(address token, uint256 amount) public view returns (uint256) {
    AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[token]);
    (, int256 price,,,) = priceFeed.staleCheckLatestRoundData();
    uint256 tokenPrecision = 10 ** IERC20Metadata(token).decimals();

    return (uint256(price) * ADDITIONAL_FEED_PRECISION * amount) / tokenPrecision;
  }
}