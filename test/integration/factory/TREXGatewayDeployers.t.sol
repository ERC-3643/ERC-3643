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

import {
    BatchMaxLengthExceeded,
    DeployerAlreadyExists,
    DeployerDoesNotExist,
    OnlyAdminCall
} from "contracts/factory/TREXGateway.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewayDeployersTest
/// @notice Tests how the gateway's admins (its owner and its agents) add and remove the accounts allowed to deploy
///  suites through it.
/// @dev Starts from {TREXGatewayTestBase}: `deployer` owns `gateway`, `gatewayAgent` is one of its agents, and the
///  gateway has no deployer. `newDeployer` is the account the tests make a deployer.
contract TREXGatewayDeployersTest is TREXGatewayTestBase {

    address internal newDeployer = makeAddr("newDeployer");

    // ----- addDeployer -----

    function test_addDeployer_OwnerAddsADeployer() public {
        vm.expectEmit(address(gateway));
        emit DeployerAdded(newDeployer);
        vm.prank(deployer);
        gateway.addDeployer(newDeployer);

        assertTrue(gateway.isDeployer(newDeployer), "the new deployer should be added");
    }

    function test_addDeployer_AgentAddsADeployer() public {
        vm.expectEmit(address(gateway));
        emit DeployerAdded(newDeployer);
        vm.prank(gatewayAgent);
        gateway.addDeployer(newDeployer);

        assertTrue(gateway.isDeployer(newDeployer), "the new deployer should be added");
    }

    function test_addDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.addDeployer(anotherWallet);
    }

    function test_addDeployer_RevertWhen_OwnerAddsAnExistingDeployer() public {
        vm.startPrank(deployer);
        gateway.addDeployer(newDeployer);

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, newDeployer));
        gateway.addDeployer(newDeployer);
        vm.stopPrank();
    }

    function test_addDeployer_RevertWhen_AgentAddsAnExistingDeployer() public {
        vm.startPrank(gatewayAgent);
        gateway.addDeployer(newDeployer);

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, newDeployer));
        gateway.addDeployer(newDeployer);
        vm.stopPrank();
    }

    // ----- batchAddDeployer -----

    function test_batchAddDeployer_OwnerAddsOneDeployer() public {
        vm.expectEmit(address(gateway));
        emit DeployerAdded(newDeployer);
        vm.prank(deployer);
        gateway.batchAddDeployer(_addressArray(newDeployer));

        assertTrue(gateway.isDeployer(newDeployer), "the new deployer should be added");
    }

    function test_batchAddDeployer_AgentAddsOneDeployer() public {
        vm.expectEmit(address(gateway));
        emit DeployerAdded(newDeployer);
        vm.prank(gatewayAgent);
        gateway.batchAddDeployer(_addressArray(newDeployer));

        assertTrue(gateway.isDeployer(newDeployer), "the new deployer should be added");
    }

    function test_batchAddDeployer_OwnerAddsTenDeployers() public {
        address[] memory newDeployers = _newAddresses(10);

        _expectDeployersAdded(newDeployers);
        vm.prank(deployer);
        gateway.batchAddDeployer(newDeployers);

        _assertAllAreDeployers(newDeployers);
    }

    function test_batchAddDeployer_AgentAddsTenDeployers() public {
        address[] memory newDeployers = _newAddresses(10);

        _expectDeployersAdded(newDeployers);
        vm.prank(gatewayAgent);
        gateway.batchAddDeployer(newDeployers);

        _assertAllAreDeployers(newDeployers);
    }

    function test_batchAddDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchAddDeployer(_addressArray(anotherWallet));
    }

    function test_batchAddDeployer_RevertWhen_MoreThanFiveHundredDeployers() public {
        address[] memory newDeployers = _repeatedAddress(newDeployer, MAX_BATCH_LENGTH + 1);

        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_BATCH_LENGTH));
        gateway.batchAddDeployer(newDeployers);
    }

    /// @dev Nine new deployers and an existing one, at any position: the whole batch is refused.
    function testFuzz_batchAddDeployer_RevertWhen_OwnerBatchIncludesAnExistingDeployer(uint256 _position) public {
        vm.startPrank(deployer);
        gateway.addDeployer(newDeployer);
        address[] memory batch = _withAddressAt(_newAddresses(9), newDeployer, bound(_position, 0, 9));

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, newDeployer));
        gateway.batchAddDeployer(batch);
        vm.stopPrank();
    }

    /// @dev Nine new deployers and an existing one, at any position: the whole batch is refused.
    function testFuzz_batchAddDeployer_RevertWhen_AgentBatchIncludesAnExistingDeployer(uint256 _position) public {
        vm.startPrank(gatewayAgent);
        gateway.addDeployer(newDeployer);
        address[] memory batch = _withAddressAt(_newAddresses(9), newDeployer, bound(_position, 0, 9));

        vm.expectRevert(abi.encodeWithSelector(DeployerAlreadyExists.selector, newDeployer));
        gateway.batchAddDeployer(batch);
        vm.stopPrank();
    }

    // ----- removeDeployer -----

    function test_removeDeployer_RemovesTheDeployer() public {
        vm.startPrank(deployer);
        gateway.addDeployer(newDeployer);

        vm.expectEmit(address(gateway));
        emit DeployerRemoved(newDeployer);
        gateway.removeDeployer(newDeployer);
        vm.stopPrank();

        assertFalse(gateway.isDeployer(newDeployer), "the deployer should be removed");
    }

    function test_removeDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.removeDeployer(newDeployer);
    }

    function test_removeDeployer_RevertWhen_DeployerDoesNotExist() public {
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, newDeployer));
        gateway.removeDeployer(newDeployer);
    }

    // ----- batchRemoveDeployer -----

    function test_batchRemoveDeployer_OwnerRemovesTheDeployer() public {
        vm.startPrank(deployer);
        gateway.addDeployer(newDeployer);

        vm.expectEmit(address(gateway));
        emit DeployerRemoved(newDeployer);
        gateway.batchRemoveDeployer(_addressArray(newDeployer));
        vm.stopPrank();

        assertFalse(gateway.isDeployer(newDeployer), "the deployer should be removed");
    }

    function test_batchRemoveDeployer_AgentRemovesTheDeployers() public {
        address[] memory deployers = _newAddresses(10);
        vm.prank(deployer);
        gateway.batchAddDeployer(deployers);

        for (uint256 i = 0; i < deployers.length; ++i) {
            vm.expectEmit(address(gateway));
            emit DeployerRemoved(deployers[i]);
        }
        vm.prank(gatewayAgent);
        gateway.batchRemoveDeployer(deployers);

        for (uint256 i = 0; i < deployers.length; ++i) {
            assertFalse(gateway.isDeployer(deployers[i]), "every deployer should be removed");
        }
    }

    function test_batchRemoveDeployer_RevertWhen_SenderIsNotAnAdmin() public {
        vm.prank(anotherWallet);
        vm.expectRevert(OnlyAdminCall.selector);
        gateway.batchRemoveDeployer(_addressArray(newDeployer));
    }

    function test_batchRemoveDeployer_RevertWhen_DeployerDoesNotExist() public {
        vm.prank(deployer);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, newDeployer));
        gateway.batchRemoveDeployer(_addressArray(newDeployer));
    }

    /// @dev Nine deployers and, last, an account that is not one: the whole batch is refused.
    function test_batchRemoveDeployer_RevertWhen_TheBatchIncludesANonDeployer() public {
        address[] memory deployers = _newAddresses(9);
        vm.prank(deployer);
        gateway.batchAddDeployer(deployers);
        address[] memory batch = _withAddressAt(deployers, newDeployer, 9);

        vm.prank(gatewayAgent);
        vm.expectRevert(abi.encodeWithSelector(DeployerDoesNotExist.selector, newDeployer));
        gateway.batchRemoveDeployer(batch);
    }

    function test_batchRemoveDeployer_RevertWhen_MoreThanFiveHundredDeployers() public {
        address[] memory deployers = _repeatedAddress(newDeployer, MAX_BATCH_LENGTH + 1);

        vm.prank(gatewayAgent);
        vm.expectRevert(abi.encodeWithSelector(BatchMaxLengthExceeded.selector, MAX_BATCH_LENGTH));
        gateway.batchRemoveDeployer(deployers);
    }

    // ----- Helpers -----

    /// @dev Expects one DeployerAdded event per account of `_deployers`, in order.
    function _expectDeployersAdded(address[] memory _deployers) private {
        for (uint256 i = 0; i < _deployers.length; ++i) {
            vm.expectEmit(address(gateway));
            emit DeployerAdded(_deployers[i]);
        }
    }

    /// @dev Asserts that every account of `_accounts` is a deployer of the gateway.
    function _assertAllAreDeployers(address[] memory _accounts) private view {
        for (uint256 i = 0; i < _accounts.length; ++i) {
            assertTrue(gateway.isDeployer(_accounts[i]), "every account of the batch should be a deployer");
        }
    }

}
