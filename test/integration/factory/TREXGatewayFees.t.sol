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

import { ITREXGateway } from "contracts/factory/ITREXGateway.sol";
import {
    BatchMaxLengthExceeded,
    DeploymentFeesAlreadyDisabled,
    DeploymentFeesAlreadyEnabled,
    DiscountOutOfRange,
    OnlyAdminCall,
    ZeroAddress
} from "contracts/factory/TREXGateway.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewayFeesTest
/// @notice Tests the deployment fee of the gateway: turning it on and off, its amount, token and collector, and the
///  discounts admins give.
/// @dev Starts from {TREXGatewayTestBase}: `deployer` owns `gateway`, `gatewayAgent` is one of its agents, and fees
///  are off. The suite's token stands in for the fee token in the fee settings tests; any address works there.
contract TREXGatewayFeesTest is TREXGatewayTestBase {

    // ----- enableDeploymentFee -----

    function test_enableDeploymentFee_SetsTheNewStatus() public {
        assertFalse(gateway.isDeploymentFeeEnabled(), "fees should start disabled");

        vm.expectEmit(address(gateway));
        emit DeploymentFeeEnabled(true);
        vm.prank(deployer);
        gateway.enableDeploymentFee(true);

        assertTrue(gateway.isDeploymentFeeEnabled(), "fees should be enabled");
    }

    function test_enableDeploymentFee_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.enableDeploymentFee(true);
    }

    function test_enableDeploymentFee_RevertWhen_StatusDoesNotChange() public {
        vm.startPrank(deployer);
        vm.expectRevert(DeploymentFeesAlreadyDisabled.selector);
        gateway.enableDeploymentFee(false);

        gateway.enableDeploymentFee(true);
        vm.expectRevert(DeploymentFeesAlreadyEnabled.selector);
        gateway.enableDeploymentFee(true);
        vm.stopPrank();
    }

    // ----- setDeploymentFee -----

    function test_setDeploymentFee_SetsTheFeeAmountTokenAndCollector() public {
        vm.expectEmit(address(gateway));
        emit DeploymentFeeSet(DEPLOYMENT_FEE, address(token), deployer);
        vm.prank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);

        ITREXGateway.Fee memory deploymentFee = gateway.getDeploymentFee();
        assertEq(deploymentFee.fee, DEPLOYMENT_FEE, "fee");
        assertEq(deploymentFee.feeToken, address(token), "fee token");
        assertEq(deploymentFee.feeCollector, deployer, "fee collector");
    }

    function test_setDeploymentFee_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), anotherWallet);
    }

    function test_setDeploymentFee_RevertWhen_FeeTokenOrCollectorIsTheZeroAddress() public {
        vm.startPrank(deployer);
        vm.expectRevert(ZeroAddress.selector);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(0), deployer);

        vm.expectRevert(ZeroAddress.selector);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), address(0));
        vm.stopPrank();
    }

    // ----- applyFeeDiscount -----

    function test_applyFeeDiscount_AppliesTheDiscount() public {
        vm.startPrank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);
        assertEq(gateway.calculateFee(requester), DEPLOYMENT_FEE, "full fee before the discount");

        vm.expectEmit(address(gateway));
        emit FeeDiscountApplied(requester, HALF_DISCOUNT);
        gateway.applyFeeDiscount(requester, HALF_DISCOUNT);
        vm.stopPrank();

        assertEq(gateway.calculateFee(requester), DEPLOYMENT_FEE / 2, "half fee after the discount");
    }

    function test_applyFeeDiscount_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.applyFeeDiscount(requester, HALF_DISCOUNT);
    }

    function test_applyFeeDiscount_RevertWhen_DiscountIsOutOfRange() public {
        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.applyFeeDiscount(requester, OUT_OF_RANGE_DISCOUNT);
    }

    // ----- batchApplyFeeDiscount -----

    function test_batchApplyFeeDiscount_OwnerAppliesTheDiscount() public {
        vm.startPrank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);

        vm.expectEmit(address(gateway));
        emit FeeDiscountApplied(requester, HALF_DISCOUNT);
        gateway.batchApplyFeeDiscount(_addressArray(requester), _discounts(HALF_DISCOUNT, 1));
        vm.stopPrank();

        assertEq(gateway.calculateFee(requester), DEPLOYMENT_FEE / 2, "half fee after the discount");
    }

    function test_batchApplyFeeDiscount_AgentAppliesTheDiscounts() public {
        address[] memory accounts = _newAddresses(10);
        uint16[] memory discounts = _discounts(HALF_DISCOUNT, 10);
        vm.prank(deployer);
        gateway.setDeploymentFee(DEPLOYMENT_FEE, address(token), deployer);

        for (uint256 i = 0; i < accounts.length; ++i) {
            vm.expectEmit(address(gateway));
            emit FeeDiscountApplied(accounts[i], discounts[i]);
        }
        vm.prank(gatewayAgent);
        gateway.batchApplyFeeDiscount(accounts, discounts);

        for (uint256 i = 0; i < accounts.length; ++i) {
            assertEq(gateway.calculateFee(accounts[i]), DEPLOYMENT_FEE / 2, "half fee after the discount");
        }
    }

    function test_batchApplyFeeDiscount_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchApplyFeeDiscount(_addressArray(requester), _discounts(HALF_DISCOUNT, 1));
    }

    function test_batchApplyFeeDiscount_RevertWhen_DiscountIsOutOfRange() public {
        vm.prank(deployer);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.batchApplyFeeDiscount(_addressArray(requester), _discounts(OUT_OF_RANGE_DISCOUNT, 1));
    }

    function test_batchApplyFeeDiscount_RevertWhen_MoreThanFiveHundredEntries() public {
        address[] memory accounts = _repeatedAddress(requester, MAX_BATCH_LENGTH + 1);
        uint16[] memory discounts = _discounts(HALF_DISCOUNT, MAX_BATCH_LENGTH + 1);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_BATCH_LENGTH));
        gateway.batchApplyFeeDiscount(accounts, discounts);
    }

    /// @dev Nine valid discounts, then one out of range: the whole batch is refused.
    function testFuzz_batchApplyFeeDiscount_RevertWhen_TheLastDiscountIsOutOfRange(uint16 _validDiscount) public {
        address[] memory accounts = _newAddresses(10);
        uint16[] memory discounts = _discounts(uint16(bound(_validDiscount, 0, FULL_DISCOUNT - 1)), 10);
        discounts[9] = OUT_OF_RANGE_DISCOUNT;

        vm.prank(gatewayAgent);
        vm.expectRevert(DiscountOutOfRange.selector);
        gateway.batchApplyFeeDiscount(accounts, discounts);
    }

}
