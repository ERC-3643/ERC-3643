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
    PublicCannotDeployOnBehalf
} from "contracts/factory/TREXGateway.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewayFuzzTest
/// @notice Checks the fee arithmetic, the batch limits and the deployment rules of the gateway, for any amount,
///  discount and token owner.
/// @dev Each test takes random inputs from Forge and runs 2,000 times; `bound` maps a random input into the range the
///  property needs. Starts from {TREXGatewayTestBase}, with public deployments on: anyone may deploy a suite for
///  itself.
contract TREXGatewayFuzzTest is TREXGatewayTestBase {

    /// @dev Upper bound of the fuzzed fees paid in a real fee token: large enough for any real fee.
    uint256 internal constant MAX_FEE = 1e30;

    function setUp() public override {
        super.setUp();
        _allowPublicDeployments();
    }

    // ----- Fees -----

    function testFuzz_calculateFee_AppliesTheDiscountInBasisPoints(uint256 _fee, uint16 _discount) public {
        uint256 fee = bound(_fee, 0, type(uint256).max / FULL_DISCOUNT);
        uint16 discount = uint16(bound(_discount, 0, FULL_DISCOUNT));
        vm.startPrank(deployer);
        gateway.setDeploymentFee(fee, address(token), deployer);
        gateway.applyFeeDiscount(bobWallet, discount);
        vm.stopPrank();

        uint256 discountedFee = gateway.calculateFee(bobWallet);

        uint256 discountAmount = (fee * discount) / FULL_DISCOUNT;
        assertEq(discountedFee, fee - discountAmount, "discounted fee");
        assertLe(discountedFee, fee, "a discount never raises the fee");
        assertEq(gateway.calculateFee(aliceWallet), fee, "no discount, full fee");
    }

    /// @dev The requester pays exactly `calculateFee` to the collector, and nothing at all with a full discount.
    function testFuzz_deployTREXSuite_ChargesExactlyTheDiscountedFee(uint256 _fee, uint16 _discount) public {
        uint256 fee = bound(_fee, 0, MAX_FEE);
        uint16 discount = uint16(bound(_discount, 0, FULL_DISCOUNT));
        address collector = makeAddr("feeCollector");
        vm.startPrank(deployer);
        TestERC20 feeToken = new TestERC20("FeeToken", "FT");
        feeToken.mint(requester, fee);
        gateway.setDeploymentFee(fee, address(feeToken), collector);
        gateway.enableDeploymentFee(true);
        gateway.applyFeeDiscount(requester, discount);
        vm.stopPrank();
        uint256 expectedFee = gateway.calculateFee(requester);
        vm.prank(requester);
        feeToken.approve(address(gateway), fee);

        vm.prank(requester);
        gateway.deployTREXSuite(_tokenDetails(requester, "Token name", "SYM"), _noClaims());

        assertEq(feeToken.balanceOf(collector), expectedFee, "collected fee");
        assertEq(feeToken.balanceOf(requester), fee - expectedFee, "requester balance");
    }

    function testFuzz_applyFeeDiscount_RevertWhen_TheDiscountIsAboveOneHundredPercent(uint16 _discount) public {
        uint16 discount = uint16(bound(_discount, FULL_DISCOUNT + 1, type(uint16).max));

        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.applyFeeDiscount(bobWallet, discount);
    }

    // ----- Deployment rules -----

    /// @dev Whoever deploys for themselves owns the suite and becomes the registered owner of its fresh IRS.
    function testFuzz_deployTREXSuite_GivesTheSuiteAndItsIRSToTheRequester(address _requester, string memory _name)
        public
    {
        _assumeSafeOwner(_requester);
        vm.assume(bytes(_name).length > 0);

        vm.prank(_requester);
        gateway.deployTREXSuite(_tokenDetails(_requester, _name, "SYM"), _noClaims());

        // The gateway uses the owner's address, in lowercase hexadecimal, followed by the name as the factory salt.
        string memory salt = string.concat(vm.toLowercase(vm.toString(_requester)), _name);
        Token deployedToken = Token(trexFactory.getToken(salt));
        address newStorage = address(deployedToken.identityRegistry().identityStorage());
        assertEq(deployedToken.owner(), _requester, "token owner");
        assertEq(gateway.getIRSOwner(newStorage), _requester, "IRS owner of the new storage");
        assertTrue(gateway.isIRSUsageAuthorized(newStorage, _requester), "the requester may reuse the storage");
    }

    function testFuzz_deployTREXSuite_RevertWhen_APublicRequesterDeploysForSomeoneElse(address _owner) public {
        vm.assume(_owner != requester);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(_owner, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(requester);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- Batch limits -----

    function testFuzz_batchDeployTREXSuite_RevertWhen_MoreThanFiveSuites(uint256 _count) public {
        uint256 count = bound(_count, MAX_SUITES_PER_BATCH + 1, 20);
        ITREXFactory.TokenDetails[] memory tokenDetails = new ITREXFactory.TokenDetails[](count);
        ITREXFactory.ClaimDetails[] memory claimDetails = new ITREXFactory.ClaimDetails[](count);

        vm.prank(requester);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_SUITES_PER_BATCH));
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function testFuzz_batchAddDeployer_RevertWhen_MoreThanFiveHundredDeployers(uint256 _count) public {
        uint256 count = bound(_count, MAX_BATCH_LENGTH + 1, MAX_BATCH_LENGTH + 200);
        address[] memory deployers = new address[](count);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_BATCH_LENGTH));
        gateway.batchAddDeployer(deployers);
    }

    function testFuzz_batchApplyFeeDiscount_RevertWhen_MoreThanFiveHundredEntries(uint256 _count) public {
        uint256 count = bound(_count, MAX_BATCH_LENGTH + 1, MAX_BATCH_LENGTH + 200);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_BATCH_LENGTH));
        gateway.batchApplyFeeDiscount(new address[](count), new uint16[](count));
    }

    // ----- Helpers -----

    /// @dev An owner the ONCHAINID factory accepts, and that is none of the contracts the deployment touches.
    function _assumeSafeOwner(address _owner) private view {
        vm.assume(_owner != address(0) && _owner.code.length == 0);
        assumeNotPrecompile(_owner);
        assumeNotForgeAddress(_owner);
    }

}
