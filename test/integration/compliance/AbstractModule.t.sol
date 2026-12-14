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

/// @title AbstractModuleTest
/// @notice Tests AbstractModule, the base of compliance modules deployed without proxy: binding to compliances and the
///  guards on module calls.
/// @dev No module of the suite uses this base, so the tests run on NonPlugAndPlayModule. `setUp` deploys one that
///  accepts every compliance and adds it to `compliance`, which binds the module to that compliance.
contract AbstractModuleTest is TREXSuiteTest {

    /// @dev Copies of the events of IModule that the tests expect. Solidity 0.8.17 cannot emit an event declared in
    ///  another contract (`emit IModule.Event` needs 0.8.21), so `vm.expectEmit` is given these.
    event ComplianceBound(address indexed _compliance);
    event ComplianceUnbound(address indexed _compliance);

    /// @dev Bound to `compliance`.
    NonPlugAndPlayModule internal module;

    /// @dev Owned by `deployer`, with `module` added.
    ModularCompliance internal compliance;

    /// @dev A compliance that `module` is not bound to. The module never calls a compliance, so this is a plain
    ///  address.
    address internal otherCompliance = makeAddr("otherCompliance");

    function setUp() public override {
        super.setUp();
        module = new NonPlugAndPlayModule({ _acceptsCompliances: true });
        compliance = _deployModularCompliance();

        vm.prank(deployer);
        compliance.addModule(address(module));
    }

    // ----- name / isPlugAndPlay / canComplianceBind -----

    function test_name_ReturnsNonPlugAndPlayModule() public view {
        assertEq(module.name(), "NonPlugAndPlayModule", "name");
    }

    function test_isPlugAndPlay_ReturnsFalse() public view {
        assertFalse(module.isPlugAndPlay(), "the module should not be plug and play");
    }

    function test_canComplianceBind_ReturnsTheAnswerSetAtDeployment() public {
        NonPlugAndPlayModule refusingModule = new NonPlugAndPlayModule({ _acceptsCompliances: false });

        assertTrue(module.canComplianceBind(otherCompliance), "the module of setUp should accept");
        assertFalse(refusingModule.canComplianceBind(otherCompliance), "the refusing module should refuse");
    }

    // ----- moduleCheck -----

    function test_moduleCheck_AllowsEveryTransfer() public view {
        assertTrue(module.moduleCheck(aliceWallet, bobWallet, 1, address(compliance)), "should allow");
    }

    // ----- onlyComplianceCall -----

    /// @dev The hooks a compliance calls after a transfer, a mint or a burn run for a bound compliance.
    function test_onlyComplianceCall_LetsABoundComplianceThrough() public {
        vm.startPrank(address(compliance));
        module.moduleTransferAction(aliceWallet, bobWallet, 1);
        module.moduleMintAction(aliceWallet, 1);
        module.moduleBurnAction(aliceWallet, 1);
        vm.stopPrank();
    }

    function test_onlyComplianceCall_RevertWhen_SenderIsNotABoundCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only bound compliance can call"));
        module.moduleMintAction(aliceWallet, 1);
    }

    // ----- bindCompliance -----

    function test_bindCompliance_BindsTheCompliance_WhenTheComplianceAddsTheModule() public {
        ModularCompliance newCompliance = _deployModularCompliance();

        vm.expectEmit(address(module));
        emit ComplianceBound(address(newCompliance));
        vm.prank(deployer);
        newCompliance.addModule(address(module));

        assertTrue(module.isComplianceBound(address(newCompliance)), "the new compliance should be bound");
    }

    function test_bindCompliance_RevertWhen_ComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        module.bindCompliance(address(0));
    }

    function test_bindCompliance_RevertWhen_ComplianceIsAlreadyBound() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("compliance already bound"));
        module.bindCompliance(address(compliance));
    }

    /// @dev A compliance binds itself: nobody else may bind it.
    function test_bindCompliance_RevertWhen_SenderIsNotTheCompliance() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("only compliance contract can call"));
        module.bindCompliance(otherCompliance);
    }

    // ----- unbindCompliance -----

    function test_unbindCompliance_UnbindsTheCompliance_WhenTheComplianceRemovesTheModule() public {
        vm.expectEmit(address(module));
        emit ComplianceUnbound(address(compliance));
        vm.prank(deployer);
        compliance.removeModule(address(module));

        assertFalse(module.isComplianceBound(address(compliance)), "the compliance should be unbound");
    }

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

    /// @dev A compliance unbinds itself: even a bound compliance may not unbind another one.
    function test_unbindCompliance_RevertWhen_ABoundComplianceUnbindsAnotherOne() public {
        vm.prank(address(compliance));
        vm.expectRevert(bytes("only compliance contract can call"));
        module.unbindCompliance(otherCompliance);
    }

    // ----- onlyBoundCompliance -----

    function test_onlyBoundCompliance_AcceptsOnlyABoundComplianceAsArgument() public {
        module.setLimit(address(compliance), 7);
        assertEq(module.limitOf(address(compliance)), 7, "limit of the bound compliance");

        vm.expectRevert(bytes("compliance not bound"));
        module.setLimit(otherCompliance, 7);
    }

}
