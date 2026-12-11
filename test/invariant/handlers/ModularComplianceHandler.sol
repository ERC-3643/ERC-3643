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
/// @notice Adds and removes modules from a fixed pool, more modules than the compliance can hold, and keeps a ghost
///         copy of which pool modules should be bound.
contract ModularComplianceHandler is Test {

    ModularCompliance public immutable compliance;
    address public immutable owner;

    address[] internal pool;
    /// @dev Pool module => whether it should be bound (named mapping keys need solc 0.8.18).
    mapping(address => bool) public ghostBound;
    uint256 public ghostBoundCount;

    uint256 public callsAddModule;
    uint256 public callsRemoveModule;
    uint256 public successfulAdds;
    uint256 public successfulRemoves;

    constructor(ModularCompliance _compliance, address _owner, address[] memory _pool) {
        compliance = _compliance;
        owner = _owner;
        pool = _pool;
    }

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

    function poolSize() external view returns (uint256) {
        return pool.length;
    }

    function poolAt(uint256 _index) external view returns (address) {
        return pool[_index];
    }

}
