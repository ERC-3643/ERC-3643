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

import { StdInvariant } from "@forge-std/StdInvariant.sol";
import { console } from "@forge-std/console.sol";

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";
import { TestModule } from "contracts/compliance/modular/modules/TestModule.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { ModularComplianceHandler } from "test/invariant/handlers/ModularComplianceHandler.sol";

/// @title ModularComplianceInvariants
/// @notice Checks five properties of the module set of a ModularCompliance that must hold after any sequence of module
///  additions and removals.
/// @dev How an invariant test runs: Forge calls the functions of the handler in random order with random arguments
///  (256 runs of 64 calls, see foundry.toml) and, after each call, checks every `invariant_` function below. The
///  handler keeps a "ghost" copy of what the state should be, which the invariants compare with the contract.
///
///  Starts from the suite of {TREXSuiteTest}; the token gets a ModularCompliance with no module, and the handler picks
///  from a pool of 30 TestModules, more than the 25 the compliance can hold.
///
///  Invariants:
///   INV-1  getModules().length <= 25 and equals the ghost count of bound modules
///   INV-2  a pool module is listed exactly once when isModuleBound, and not at all otherwise; the ghost agrees
///   INV-3  the module's own view agrees: isComplianceBound(compliance) == isModuleBound(module)
///   INV-4  every listed module comes from the pool
///   INV-5  the compliance stays bound to the token
contract ModularComplianceInvariants is StdInvariant, TREXSuiteTest {

    /// @dev The handler picks from 30 modules; the compliance accepts at most 25.
    uint256 internal constant POOL_SIZE = 30;
    uint256 internal constant MAX_MODULES = 25;

    /// @dev Bound to the suite's token, owned by `deployer`.
    ModularCompliance internal compliance;
    ModularComplianceHandler internal handler;

    function setUp() public override {
        super.setUp();
        compliance = _deployModularComplianceProxy();
        vm.prank(deployer);
        token.setCompliance(address(compliance));

        address[] memory pool = new address[](POOL_SIZE);
        for (uint256 i = 0; i < POOL_SIZE; ++i) {
            pool[i] = address(_deployTestModule());
        }
        handler = new ModularComplianceHandler(compliance, deployer, pool);

        targetContract(address(handler));
        // Additions three times as likely as removals, so that runs reach the 25-module limit.
        bytes4[] memory selectors = new bytes4[](4);
        selectors[0] = ModularComplianceHandler.addModule.selector;
        selectors[1] = ModularComplianceHandler.addModule.selector;
        selectors[2] = ModularComplianceHandler.addModule.selector;
        selectors[3] = ModularComplianceHandler.removeModule.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

    /// INV-1
    function invariant_moduleCountStaysWithinTheLimit() public view {
        uint256 count = compliance.getModules().length;
        assertLe(count, MAX_MODULES, "INV-1 more than 25 modules");
        assertEq(count, handler.ghostBoundCount(), "INV-1 module count drifted from the model");
    }

    /// INV-2
    function invariant_listAndBoundFlagsDescribeTheSameSet() public view {
        address[] memory modules = compliance.getModules();
        for (uint256 i = 0; i < handler.poolSize(); ++i) {
            address module = handler.poolAt(i);
            bool isBound = compliance.isModuleBound(module);
            assertEq(isBound, handler.ghostBound(module), "INV-2 bound flag drifted from the model");
            uint256 expectedOccurrences = isBound ? 1 : 0;
            assertEq(_occurrences(modules, module), expectedOccurrences, "INV-2 list and bound flag disagree");
        }
    }

    /// INV-3
    function invariant_modulesAgreeOnTheirBinding() public view {
        for (uint256 i = 0; i < handler.poolSize(); ++i) {
            address module = handler.poolAt(i);
            assertEq(
                TestModule(module).isComplianceBound(address(compliance)),
                compliance.isModuleBound(module),
                "INV-3 module and compliance disagree on the binding"
            );
        }
    }

    /// INV-4
    function invariant_onlyPoolModulesAreListed() public view {
        address[] memory modules = compliance.getModules();
        for (uint256 i = 0; i < modules.length; ++i) {
            assertTrue(handler.ghostBound(modules[i]), "INV-4 a listed module was never added");
        }
    }

    /// INV-5
    function invariant_complianceStaysBoundToTheToken() public view {
        assertEq(compliance.getTokenBound(), address(token), "INV-5 compliance unbound");
    }

    /// @notice How often each action ran and succeeded (visible with `forge test -vv`).
    function invariant_callSummary() public view {
        console.log("addModule     ", handler.callsAddModule(), "succeeded", handler.successfulAdds());
        console.log("removeModule  ", handler.callsRemoveModule(), "succeeded", handler.successfulRemoves());
        console.log("bound modules ", compliance.getModules().length);
    }

    // ----- Helpers -----

    /// @dev How many times `_module` is in `_list`.
    function _occurrences(address[] memory _list, address _module) private pure returns (uint256 count) {
        for (uint256 i = 0; i < _list.length; ++i) {
            if (_list[i] == _module) {
                ++count;
            }
        }
    }

}
