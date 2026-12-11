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

import { Test } from "@forge-std/Test.sol";

import { ModularCompliance } from "contracts/compliance/modular/ModularCompliance.sol";

/// @title ModularComplianceHandler
/// @notice The actions the compliance invariant suite performs in random order: adding and removing modules.
/// @dev Forge calls the external functions of this contract in random sequences. Each one picks a module from a fixed
///  pool with its random seed, calls the compliance as its owner, and swallows the revert if the compliance refuses.
///  On success it updates a "ghost" copy of which pool modules should be bound.
contract ModularComplianceHandler is Test {

    ModularCompliance public immutable compliance;
    /// @dev The owner of the compliance, the only account that can add and remove modules.
    address public immutable owner;

    /// @dev The modules the handler picks from: more than the compliance can hold.
    address[] internal pool;

    /// @notice Pool module => whether it should be bound. Solidity 0.8.17 cannot name mapping keys (0.8.18 can).
    mapping(address => bool) public ghostBound;
    /// @notice How many pool modules should be bound.
    uint256 public ghostBoundCount;

    // Call counters, for the call summary.
    uint256 public callsAddModule;
    uint256 public callsRemoveModule;
    uint256 public successfulAdds;
    uint256 public successfulRemoves;

    constructor(ModularCompliance _compliance, address _owner, address[] memory _pool) {
        compliance = _compliance;
        owner = _owner;
        pool = _pool;
    }

    /// @dev Adds the pool module that `_moduleSeed` picks.
    function addModule(uint256 _moduleSeed) external {
        ++callsAddModule;
        address module = pool[_moduleSeed % pool.length];
        vm.prank(owner);
        try compliance.addModule(module) {
            ++successfulAdds;
            ghostBound[module] = true;
            ++ghostBoundCount;
        } catch { }
    }

    /// @dev Removes the pool module that `_moduleSeed` picks.
    function removeModule(uint256 _moduleSeed) external {
        ++callsRemoveModule;
        address module = pool[_moduleSeed % pool.length];
        vm.prank(owner);
        try compliance.removeModule(module) {
            ++successfulRemoves;
            ghostBound[module] = false;
            --ghostBoundCount;
        } catch { }
    }

    /// @notice The number of modules in the pool.
    function poolSize() external view returns (uint256) {
        return pool.length;
    }

    /// @notice The pool module at `_index`.
    function poolAt(uint256 _index) external view returns (address) {
        return pool[_index];
    }

}
