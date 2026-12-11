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

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { NonPlugAndPlayModule } from "test/integration/mocks/NonPlugAndPlayModule.sol";

/// @dev The non-upgradeable module base, AbstractModule, through NonPlugAndPlayModule.
contract AbstractModuleTest is TREXSuiteTest {

    /// @dev Mirror IModule: solc 0.8.17 cannot emit an event through its interface name.
    event ComplianceBound(address indexed _compliance);
    event ComplianceUnbound(address indexed _compliance);

    NonPlugAndPlayModule internal module;

    /// @dev Owned by `deployer`, with `module` bound.
    ModularCompliance internal compliance;

    function setUp() public override {
        super.setUp();
        module = new NonPlugAndPlayModule(true);
        compliance = _deployModularCompliance();

        vm.expectEmit(address(module));
        emit ComplianceBound(address(compliance));
        vm.prank(deployer);
        compliance.addModule(address(module));
    }

    // ----- Module description -----

    function test_description_NamesAModuleThatIsNotPlugAndPlay() public {
        assertEq(module.name(), "NonPlugAndPlayModule", "name");
        assertFalse(module.isPlugAndPlay(), "not plug and play");
        assertTrue(module.canComplianceBind(address(compliance)), "accepts compliances");
        assertFalse(new NonPlugAndPlayModule(false).canComplianceBind(address(compliance)), "refuses compliances");
    }

    // ----- bindCompliance -----

    function test_bindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.bindCompliance(address(0));
    }

    function test_bindCompliance_RevertWhen_ComplianceIsAlreadyBound() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("compliance already bound"));
        module.bindCompliance(address(compliance));
    }

    function test_bindCompliance_RevertWhen_SenderIsNotTheCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only compliance contract can call"));
        module.bindCompliance(address(defaultCompliance));
    }

    // ----- unbindCompliance -----

    function test_unbindCompliance_RevertWhen_SenderIsNotABoundCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only bound compliance can call"));
        module.unbindCompliance(anotherWallet);
    }

    function test_unbindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.unbindCompliance(address(0));
    }

    function test_unbindCompliance_RevertWhen_ABoundComplianceUnbindsAnotherOne() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("only compliance contract can call"));
        module.unbindCompliance(anotherWallet);
    }

    function test_unbindCompliance_UnbindsTheCompliance_WhenTheComplianceRemovesTheModule() public {
        vm.expectEmit(address(module));
        emit ComplianceUnbound(address(compliance));
        vm.prank(deployer);
        compliance.removeModule(address(module));

        assertFalse(module.isComplianceBound(address(compliance)), "unbound");
    }

    // ----- Compliance hooks -----

    /// @dev The token-side hooks reach the module through the compliance; anyone else is refused.
    function test_hooks_RunForTheBoundComplianceOnly() public {
        vm.startPrank(address(compliance));
        module.moduleTransferAction(aliceWallet, bobWallet, 1);
        module.moduleMintAction(aliceWallet, 1);
        module.moduleBurnAction(aliceWallet, 1);
        vm.stopPrank();

        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only bound compliance can call"));
        module.moduleMintAction(aliceWallet, 1);
    }

    function test_moduleCheck_AllowsEveryTransfer() public view {
        assertTrue(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "allowed");
    }

    // ----- onlyBoundCompliance -----

    function test_onlyBoundCompliance_ChecksTheComplianceInTheArguments() public {
        module.setLimit(address(compliance), 7);
        assertEq(module.limitOf(address(compliance)), 7, "limit of the bound compliance");

        vm.expectRevert(bytes("compliance not bound"));
        module.setLimit(anotherWallet, 7);
    }

}
