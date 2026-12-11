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
    PublicDeploymentAlreadyDisabled,
    PublicDeploymentAlreadyEnabled,
    TREXGateway,
    ZeroAddress
} from "contracts/factory/TREXGateway.sol";

import { TREXGatewayTestBase } from "test/integration/helpers/TREXGatewayTestBase.sol";

/// @title TREXGatewaySettingsTest
/// @notice Tests the owner's settings of the gateway: its factory, whether anyone may deploy, and handing the factory
///  back.
/// @dev Starts from {TREXGatewayTestBase}: `deployer` owns `gateway`, which owns the suite's TREXFactory, with public
///  deployments off.
contract TREXGatewaySettingsTest is TREXGatewayTestBase {

    // ----- setFactory -----

    function test_setFactory_SetsTheFactory() public {
        vm.prank(deployer);
        TREXGateway gatewayWithoutFactory = new TREXGateway(address(0), false);
        assertEq(gatewayWithoutFactory.getFactory(), address(0), "no factory at deployment");

        vm.expectEmit(address(gatewayWithoutFactory));
        emit FactorySet(address(trexFactory));
        vm.prank(deployer);
        gatewayWithoutFactory.setFactory(address(trexFactory));

        assertEq(gatewayWithoutFactory.getFactory(), address(trexFactory), "factory");
    }

    function test_setFactory_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setFactory(address(trexFactory));
    }

    function test_setFactory_RevertWhen_FactoryIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(ZeroAddress.selector);
        gateway.setFactory(address(0));
    }

    // ----- setPublicDeploymentStatus -----

    function test_setPublicDeploymentStatus_SetsTheNewStatus() public {
        assertFalse(gateway.getPublicDeploymentStatus(), "public deployments should start disabled");

        vm.expectEmit(address(gateway));
        emit PublicDeploymentStatusSet(true);
        vm.prank(deployer);
        gateway.setPublicDeploymentStatus(true);

        assertTrue(gateway.getPublicDeploymentStatus(), "public deployments should be enabled");
    }

    function test_setPublicDeploymentStatus_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.setPublicDeploymentStatus(true);
    }

    function test_setPublicDeploymentStatus_RevertWhen_StatusDoesNotChange() public {
        vm.startPrank(deployer);
        vm.expectRevert(PublicDeploymentAlreadyDisabled.selector);
        gateway.setPublicDeploymentStatus(false);

        gateway.setPublicDeploymentStatus(true);
        vm.expectRevert(PublicDeploymentAlreadyEnabled.selector);
        gateway.setPublicDeploymentStatus(true);
        vm.stopPrank();
    }

    // ----- transferFactoryOwnership -----

    function test_transferFactoryOwnership_TransfersTheFactoryOwnership() public {
        vm.expectEmit(address(trexFactory));
        emit OwnershipTransferred(address(gateway), deployer);
        vm.prank(deployer);
        gateway.transferFactoryOwnership(deployer);

        assertEq(trexFactory.owner(), deployer, "owner of the factory");
    }

    function test_transferFactoryOwnership_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        gateway.transferFactoryOwnership(anotherWallet);
    }

}
