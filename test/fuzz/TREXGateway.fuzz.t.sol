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
import {
    BatchMaxLengthExceeded,
    DiscountOutOfRange,
    PublicCannotDeployOnBehalf,
    TREXGateway
} from "contracts/factory/TREXGateway.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXGateway property fuzzing
/// @notice The fee arithmetic, the batch limits and the deployment rules of the gateway, over any amount, discount and
///         token owner.
contract TREXGatewayFuzzTest is TREXSuiteTest {

    uint16 internal constant FULL_DISCOUNT = 10_000; // 100%, in basis points

    /// @dev Public deployments enabled, owned by `deployer`, owner of the suite's factory.
    TREXGateway internal gateway;

    function setUp() public override {
        super.setUp();
        vm.startPrank(deployer);
        gateway = new TREXGateway(address(trexFactory), true);
        trexFactory.transferOwnership(address(gateway));
        vm.stopPrank();
    }

    // ----- Fees -----

    function testFuzz_calculateFee_AppliesTheDiscountInBasisPoints(uint256 _fee, uint16 _discount) public {
        _fee = bound(_fee, 0, type(uint256).max / FULL_DISCOUNT);
        _discount = uint16(bound(_discount, 0, FULL_DISCOUNT));
        vm.startPrank(deployer);
        gateway.setDeploymentFee(_fee, address(token), deployer);
        gateway.applyFeeDiscount(bobWallet, _discount);
        vm.stopPrank();

        uint256 fee = gateway.calculateFee(bobWallet);

        assertEq(fee, _fee - (_fee * _discount) / FULL_DISCOUNT, "discounted fee");
        assertLe(fee, _fee, "a discount never raises the fee");
        assertEq(gateway.calculateFee(aliceWallet), _fee, "no discount, full fee");
    }

    function testFuzz_applyFeeDiscount_RevertWhen_TheDiscountIsAboveOneHundredPercent(uint16 _discount) public {
        _discount = uint16(bound(_discount, FULL_DISCOUNT + 1, type(uint16).max));

        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.applyFeeDiscount(bobWallet, _discount);
    }

    /// @dev The requester pays exactly `calculateFee` to the collector, and nothing at all with a full discount.
    function testFuzz_deployTREXSuite_ChargesExactlyTheDiscountedFee(uint256 _fee, uint16 _discount) public {
        _fee = bound(_fee, 0, 1e30);
        _discount = uint16(bound(_discount, 0, FULL_DISCOUNT));
        address collector = makeAddr("feeCollector");
        vm.startPrank(deployer);
        TestERC20 feeToken = new TestERC20("FeeToken", "FT");
        feeToken.mint(anotherWallet, _fee);
        gateway.setDeploymentFee(_fee, address(feeToken), collector);
        gateway.enableDeploymentFee(true);
        gateway.applyFeeDiscount(anotherWallet, _discount);
        vm.stopPrank();
        uint256 expectedFee = gateway.calculateFee(anotherWallet);
        vm.prank(anotherWallet);
        feeToken.approve(address(gateway), _fee);

        vm.prank(anotherWallet);
        gateway.deployTREXSuite(_tokenDetails(anotherWallet, "Token name", "SYM"), _noClaims());

        assertEq(feeToken.balanceOf(collector), expectedFee, "collected fee");
        assertEq(feeToken.balanceOf(anotherWallet), _fee - expectedFee, "requester balance");
    }

    // ----- Deployment rules -----

    function testFuzz_deployTREXSuite_RevertWhen_APublicRequesterDeploysForSomeoneElse(address _owner) public {
        vm.assume(_owner != anotherWallet);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(_owner, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(anotherWallet);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    /// @dev Whoever deploys for themselves owns the suite and becomes the registered owner of its fresh IRS.
    function testFuzz_deployTREXSuite_GivesTheSuiteAndItsIRSToTheRequester(address _requester, string memory _name)
        public
    {
        _assumeSafeOwner(_requester);
        vm.assume(bytes(_name).length > 0);

        vm.prank(_requester);
        gateway.deployTREXSuite(_tokenDetails(_requester, _name, "SYM"), _noClaims());

        string memory salt = string.concat(vm.toLowercase(vm.toString(_requester)), _name);
        Token deployedToken = Token(trexFactory.getToken(salt));
        address irs = address(deployedToken.identityRegistry().identityStorage());
        assertEq(deployedToken.owner(), _requester, "token owner");
        assertEq(gateway.getIRSOwner(irs), _requester, "IRS owner");
        assertTrue(gateway.isIRSUsageAuthorized(irs, _requester), "the requester may reuse the IRS");
    }

    // ----- Batch limits -----

    function testFuzz_batchDeployTREXSuite_RevertWhen_MoreThanFiveSuites(uint256 _count) public {
        _count = bound(_count, 6, 20);
        ITREXFactory.TokenDetails[] memory tokenDetails = new ITREXFactory.TokenDetails[](_count);
        ITREXFactory.ClaimDetails[] memory claimDetails = new ITREXFactory.ClaimDetails[](_count);

        vm.prank(anotherWallet);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 5));
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function testFuzz_batchAddDeployer_RevertWhen_MoreThanFiveHundredDeployers(uint256 _count) public {
        _count = bound(_count, 501, 700);
        address[] memory deployers = new address[](_count);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 500));
        gateway.batchAddDeployer(deployers);
    }

    function testFuzz_batchApplyFeeDiscount_RevertWhen_MoreThanFiveHundredEntries(uint256 _count) public {
        _count = bound(_count, 501, 700);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, 500));
        gateway.batchApplyFeeDiscount(new address[](_count), new uint16[](_count));
    }

    // ----- Helpers -----

    /// @dev An owner the ONCHAINID factory accepts, and that is none of the contracts the deployment touches.
    function _assumeSafeOwner(address _owner) private view {
        vm.assume(_owner != address(0) && _owner.code.length == 0);
        assumeNotPrecompile(_owner);
        assumeNotForgeAddress(_owner);
    }

}
