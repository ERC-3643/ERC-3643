// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { TestERC20 } from "contracts/_testContracts/TestERC20.sol";
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { TREXGateway } from "contracts/factory/TREXGateway.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXGatewayTestBase
/// @notice Base contract of the TREXGateway tests: a gateway in front of the suite's TREXFactory, and the helpers
///  that set up its fees and check its events.
/// @dev The gateway owns the TREXFactory and lets other accounts deploy token suites through it:
///  - its owner (`deployer`, from {TREXSuiteTest}) and its agents are its admins: they manage deployers and
///    discounts;
///  - a "deployer" of the gateway is an account allowed to deploy suites, for itself or for someone else. Not to be
///    confused with the fixture's `deployer`, which owns the gateway;
///  - when public deployments are on, anyone may deploy a suite for itself;
///  - when fees are on, each suite costs a fee in an ERC-20 token, minus the requester's discount.
///
///  State at the end of `setUp`: `gateway` owns the TREXFactory, public deployments and fees are off, and
///  `gatewayAgent` is an agent of the gateway.
abstract contract TREXGatewayTestBase is TREXSuiteTest {

    /// @dev The fee of one deployment, in units of the fee token.
    uint256 internal constant DEPLOYMENT_FEE = 20_000;

    /// @dev Fee discounts, in basis points of the fee (10_000 = 100%).
    uint16 internal constant NO_DISCOUNT = 0;
    uint16 internal constant HALF_DISCOUNT = 5000; // 50%
    uint16 internal constant FULL_DISCOUNT = 10_000; // 100%
    uint16 internal constant OUT_OF_RANGE_DISCOUNT = 12_000; // 120%, refused by the gateway

    /// @dev The fee tokens {_enableDeploymentFee} gives the requester: enough for five full fees.
    uint256 internal constant REQUESTER_FEE_TOKENS = 100_000;

    /// @dev The longest batch of deployers or discounts, and the most suites in one batch deployment.
    uint16 internal constant MAX_BATCH_LENGTH = 500;
    uint16 internal constant MAX_SUITES_PER_BATCH = 5;

    /// @dev Copies of the events of ITREXGateway, ITREXFactory, IERC20 and Ownable that the tests expect. Solidity
    ///  0.8.17 cannot emit an event declared in another contract (`emit ITREXGateway.Event` needs 0.8.21), so
    ///  `vm.expectEmit` is given these.
    event FactorySet(address indexed factory);
    event PublicDeploymentStatusSet(bool indexed publicDeploymentStatus);
    event DeploymentFeeSet(uint256 indexed fee, address indexed feeToken, address indexed feeCollector);
    event DeploymentFeeEnabled(bool indexed isEnabled);
    event DeployerAdded(address indexed deployer);
    event DeployerRemoved(address indexed deployer);
    event FeeDiscountApplied(address indexed deployer, uint16 discount);
    event GatewaySuiteDeploymentProcessed(address indexed requester, address intendedOwner, uint256 feeApplied);
    event TREXSuiteDeployed(
        address indexed _token, address _ir, address _irs, address _tir, address _ctr, address _mc, string indexed _salt
    );
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event Transfer(address indexed from, address indexed to, uint256 value);

    /// @dev An agent of the gateway: an admin, like the owner, for deployers and discounts.
    address internal gatewayAgent = makeAddr("gatewayAgent");

    /// @dev The account that asks the gateway for deployments. It has no role unless a test gives it one.
    address internal requester = makeAddr("requester");

    /// @dev Owned by `deployer`, owner of the suite's TREXFactory.
    TREXGateway internal gateway;

    function setUp() public virtual override {
        super.setUp();
        gateway = _deployGateway(address(trexFactory), false);
        vm.prank(deployer);
        gateway.addAgent(gatewayAgent);
    }

    // ----- Setup helpers -----

    /// @dev Deploys a gateway owned by `deployer` and hands it the ownership of the suite's TREXFactory.
    function _deployGateway(address _factory, bool _publicDeploymentStatus) internal returns (TREXGateway newGateway) {
        vm.startPrank(deployer);
        newGateway = new TREXGateway(_factory, _publicDeploymentStatus);
        trexFactory.transferOwnership(address(newGateway));
        vm.stopPrank();
    }

    /// @dev Lets anyone deploy a suite for itself through `gateway`.
    function _allowPublicDeployments() internal {
        vm.prank(deployer);
        gateway.setPublicDeploymentStatus(true);
    }

    /// @dev Makes `requester` a deployer of `gateway`.
    function _makeRequesterADeployer() internal {
        vm.prank(deployer);
        gateway.addDeployer(requester);
    }

    /// @dev Turns fees on: DEPLOYMENT_FEE per suite, paid in a new TestERC20 to `deployer`, the fee collector.
    ///  `requester` gets REQUESTER_FEE_TOKENS fee tokens, lets the gateway spend `_approved` of them, and gets
    ///  `_discount` off its fees.
    function _enableDeploymentFee(uint256 _approved, uint16 _discount) internal returns (TestERC20 feeToken) {
        vm.startPrank(deployer);
        feeToken = new TestERC20("FeeToken", "FT");
        feeToken.mint(requester, REQUESTER_FEE_TOKENS);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(feeToken), deployer);
        gateway.enableDeploymentFee(true);
        gateway.applyFeeDiscount(requester, _discount);
        vm.stopPrank();

        vm.prank(requester);
        feeToken.approve(address(gateway), _approved);
    }

    // ----- Expectation helpers -----

    /// @dev Expects `requester` to pay `_fee` fee tokens to `deployer`, the fee collector.
    function _expectFeePaid(TestERC20 _feeToken, uint256 _fee) internal {
        vm.expectEmit(address(_feeToken));
        emit Transfer(requester, deployer, _fee);
    }

    /// @dev Expects the factory to deploy a suite, then the gateway to report it. The new contracts' addresses come
    ///  from CREATE2, so only the emitter and the name of TREXSuiteDeployed are checked.
    function _expectSuiteDeployedThroughGateway(address _requester, address _intendedOwner, uint256 _feeApplied)
        internal
    {
        vm.expectEmit(false, false, false, false, address(trexFactory));
        emit TREXSuiteDeployed(address(0), address(0), address(0), address(0), address(0), address(0), "");
        vm.expectEmit(address(gateway));
        emit GatewaySuiteDeploymentProcessed(_requester, _intendedOwner, _feeApplied);
    }

    // ----- Data helpers -----

    /// @dev The smallest valid token details for a suite owned by `_owner`.
    function _defaultTokenDetails(address _owner) internal pure returns (ITREXFactory.TokenDetails memory) {
        return _tokenDetails(_owner, "Token name", "SYM");
    }

    /// @dev `_count` suites owned by `_owner`, named "Token name 0", "Token name 1"... with symbols "SYM0", "SYM1"...
    ///  The gateway derives each salt from the owner and the name, so the names must differ.
    function _batch(address _owner, uint256 _count)
        internal
        pure
        returns (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails)
    {
        tokenDetails = new ITREXFactory.TokenDetails[](_count);
        claimDetails = new ITREXFactory.ClaimDetails[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            string memory index = vm.toString(i);
            tokenDetails[i] = _tokenDetails(_owner, string.concat("Token name ", index), string.concat("SYM", index));
            claimDetails[i] = _noClaims();
        }
    }

    /// @dev An address array of one element.
    function _addressArray(address _account) internal pure returns (address[] memory accounts) {
        accounts = new address[](1);
        accounts[0] = _account;
    }

    /// @dev `_count` distinct labelled addresses that hold no role on any gateway.
    function _newAddresses(uint256 _count) internal returns (address[] memory accounts) {
        accounts = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            accounts[i] = makeAddr(string.concat("newDeployer", vm.toString(i)));
        }
    }

    /// @dev An array holding `_account` `_count` times.
    function _repeatedAddress(address _account, uint256 _count) internal pure returns (address[] memory accounts) {
        accounts = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            accounts[i] = _account;
        }
    }

    /// @dev A copy of `_accounts` with `_inserted` inserted at index `_position`.
    function _withAddressAt(address[] memory _accounts, address _inserted, uint256 _position)
        internal
        pure
        returns (address[] memory accounts)
    {
        accounts = new address[](_accounts.length + 1);
        uint256 nextSourceIndex = 0;
        for (uint256 i = 0; i < accounts.length; ++i) {
            if (i == _position) {
                accounts[i] = _inserted;
            } else {
                accounts[i] = _accounts[nextSourceIndex];
                ++nextSourceIndex;
            }
        }
    }

    /// @dev An array holding `_discount` `_count` times.
    function _discounts(uint16 _discount, uint256 _count) internal pure returns (uint16[] memory discounts) {
        discounts = new uint16[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            discounts[i] = _discount;
        }
    }

}
