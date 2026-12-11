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
    PublicCannotDeployOnBehalf,
    PublicDeploymentsNotAllowed
} from "contracts/factory/TREXGateway.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewayDeploymentTest
/// @notice Tests who may deploy suites through the gateway, for whom, and what fee they pay.
/// @dev Starts from {TREXGatewayTestBase}: `gateway` owns the TREXFactory, public deployments and fees are off, and
///  `requester` has no role. Each test turns on what it needs: public deployments, `requester` as a deployer, fees.
///
///  The rules: a deployer of the gateway may deploy for anyone; anyone else may deploy only for itself, and only when
///  public deployments are on. With fees on, each suite costs DEPLOYMENT_FEE minus the requester's discount.
contract TREXGatewayDeploymentTest is TREXGatewayTestBase {

    // ----- deployTREXSuite -----

    function test_deployTREXSuite_PublicRequesterDeploysForFree_WhenFeesAreDisabled() public {
        _allowPublicDeployments();

        _expectSuiteDeployedThroughGateway(requester, requester, 0);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());
    }

    function test_deployTREXSuite_PublicRequesterPaysTheFullFee_WithoutDiscount() public {
        _allowPublicDeployments();
        TestERC20 feeToken = _enableDeploymentFee(DEPLOYMENT_FEE, NO_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE);
        _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - DEPLOYMENT_FEE, "fee tokens left");
    }

    function test_deployTREXSuite_PublicRequesterPaysHalfTheFee_WithAFiftyPercentDiscount() public {
        _allowPublicDeployments();
        TestERC20 feeToken = _enableDeploymentFee(DEPLOYMENT_FEE, HALF_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
        _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE / 2);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - DEPLOYMENT_FEE / 2, "fee tokens left");
    }

    function test_deployTREXSuite_DeployerDeploys_WhenPublicDeploymentsAreDisabled() public {
        _makeRequesterADeployer();

        _expectSuiteDeployedThroughGateway(requester, requester, 0);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());
    }

    function test_deployTREXSuite_DeployerDeploysOnBehalfOfSomeoneElse() public {
        _makeRequesterADeployer();

        _expectSuiteDeployedThroughGateway(requester, bobWallet, 0);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(bobWallet), _noClaims());
    }

    function test_deployTREXSuite_DeployerPaysTheFullFee_WithoutDiscount() public {
        _makeRequesterADeployer();
        TestERC20 feeToken = _enableDeploymentFee(DEPLOYMENT_FEE, NO_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE);
        _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - DEPLOYMENT_FEE, "fee tokens left");
    }

    function test_deployTREXSuite_DeployerPaysHalfTheFee_WithAFiftyPercentDiscount() public {
        _makeRequesterADeployer();
        TestERC20 feeToken = _enableDeploymentFee(DEPLOYMENT_FEE, HALF_DISCOUNT);

        _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
        _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE / 2);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - DEPLOYMENT_FEE / 2, "fee tokens left");
    }

    /// @dev A full discount skips the fee transfer altogether: no Transfer event, and a fee of 0 in the gateway event.
    function test_deployTREXSuite_DeployerPaysNoFee_WithAFullDiscount() public {
        _makeRequesterADeployer();
        TestERC20 feeToken = _enableDeploymentFee(DEPLOYMENT_FEE, FULL_DISCOUNT);

        _expectSuiteDeployedThroughGateway(requester, requester, 0);
        vm.prank(requester);
        gateway.deployTREXSuite(_defaultTokenDetails(requester), _noClaims());

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS, "fee tokens untouched");
    }

    function test_deployTREXSuite_RevertWhen_PublicDeploymentsAreDisabledAndSenderIsNotADeployer() public {
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(requester);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(requester);
        vm.expectRevert(PublicDeploymentsNotAllowed.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    function test_deployTREXSuite_RevertWhen_PublicRequesterDeploysOnBehalfOfSomeoneElse() public {
        _allowPublicDeployments();
        ITREXFactory.TokenDetails memory tokenDetails = _defaultTokenDetails(bobWallet);
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(requester);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.deployTREXSuite(tokenDetails, claimDetails);
    }

    // ----- batchDeployTREXSuite -----

    function test_batchDeployTREXSuite_PublicRequesterDeploysForFree_WhenFeesAreDisabled() public {
        _allowPublicDeployments();
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(requester, requester, 0);
        }
        vm.prank(requester);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_PublicRequesterPaysTheFullFeeForEachSuite_WithoutDiscount() public {
        _allowPublicDeployments();
        uint256 totalFee = MAX_SUITES_PER_BATCH * DEPLOYMENT_FEE;
        TestERC20 feeToken = _enableDeploymentFee(totalFee, NO_DISCOUNT);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectFeePaid(feeToken, DEPLOYMENT_FEE);
            _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE);
        }
        vm.prank(requester);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - totalFee, "fee tokens left");
    }

    function test_batchDeployTREXSuite_PublicRequesterPaysHalfTheFeeForEachSuite_WithAFiftyPercentDiscount() public {
        _allowPublicDeployments();
        uint256 totalFee = MAX_SUITES_PER_BATCH * DEPLOYMENT_FEE / 2;
        TestERC20 feeToken = _enableDeploymentFee(totalFee, HALF_DISCOUNT);
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectFeePaid(feeToken, DEPLOYMENT_FEE / 2);
            _expectSuiteDeployedThroughGateway(requester, requester, DEPLOYMENT_FEE / 2);
        }
        vm.prank(requester);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);

        assertEq(feeToken.balanceOf(requester), REQUESTER_FEE_TOKENS - totalFee, "fee tokens left");
    }

    function test_batchDeployTREXSuite_DeployerDeploys_WhenPublicDeploymentsAreDisabled() public {
        _makeRequesterADeployer();
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(requester, requester, 0);
        }
        vm.prank(requester);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_DeployerDeploysOnBehalfOfSomeoneElse() public {
        _makeRequesterADeployer();
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(bobWallet, MAX_SUITES_PER_BATCH);

        for (uint256 i = 0; i < tokenDetails.length; ++i) {
            _expectSuiteDeployedThroughGateway(requester, bobWallet, 0);
        }
        vm.prank(requester);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_RevertWhen_PublicDeploymentsAreDisabledAndSenderIsNotADeployer() public {
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);

        vm.prank(requester);
        vm.expectRevert(PublicDeploymentsNotAllowed.selector);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    /// @dev Four suites for the requester and, last, one for Bob: the whole batch is refused.
    function test_batchDeployTREXSuite_RevertWhen_PublicRequesterDeploysOneSuiteOnBehalfOfSomeoneElse() public {
        _allowPublicDeployments();
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH);
        tokenDetails[MAX_SUITES_PER_BATCH - 1] = _tokenDetails(bobWallet, "Bob's token", "BOB");

        vm.prank(requester);
        vm.expectRevert(PublicCannotDeployOnBehalf.selector);
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

    function test_batchDeployTREXSuite_RevertWhen_MoreThanFiveSuites() public {
        _allowPublicDeployments();
        (ITREXFactory.TokenDetails[] memory tokenDetails, ITREXFactory.ClaimDetails[] memory claimDetails) =
            _batch(requester, MAX_SUITES_PER_BATCH + 1);

        vm.prank(requester);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_SUITES_PER_BATCH));
        gateway.batchDeployTREXSuite(tokenDetails, claimDetails);
    }

}
