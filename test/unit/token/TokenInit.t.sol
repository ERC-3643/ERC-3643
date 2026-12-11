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

import { StdStorage, Test, stdStorage } from "@forge-std/Test.sol";

import { Token } from "contracts/token/Token.sol";

/// @dev The argument guards of Token.init, called on a bare implementation. Behind a TokenProxy the proxy constructor runs
///  the same checks first, so these guards of `init` can only be reached this way. A successful `init` is covered by
///  every suite deployment.
contract TokenInitTest is Test {

    using stdStorage for StdStorage;

    address internal identityRegistry = makeAddr("identityRegistry");
    address internal compliance = makeAddr("compliance");

    Token internal implementation;

    function setUp() public {
        implementation = new Token();
    }

    function test_init_RevertWhen_TheIdentityRegistryIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        implementation.init(address(0), compliance, "Token", "TKN", 0, address(0));
    }

    function test_init_RevertWhen_TheComplianceIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        implementation.init(identityRegistry, address(0), "Token", "TKN", 0, address(0));
    }

    function test_init_RevertWhen_TheNameIsEmpty() public {
        vm.expectRevert(bytes("invalid argument - empty string"));
        implementation.init(identityRegistry, compliance, "", "TKN", 0, address(0));
    }

    function test_init_RevertWhen_TheSymbolIsEmpty() public {
        vm.expectRevert(bytes("invalid argument - empty string"));
        implementation.init(identityRegistry, compliance, "Token", "", 0, address(0));
    }

    function test_init_RevertWhen_DecimalsAreAboveEighteen() public {
        vm.expectRevert(bytes("decimals between 0 and 18"));
        implementation.init(identityRegistry, compliance, "Token", "TKN", 19, address(0));
    }

    /// @dev Older TokenProxy versions could lose the initializer flag. The owner check refuses a second `init` there:
    ///  this test reproduces that state with an owner set and the flag still clear.
    function test_init_RevertWhen_TheTokenAlreadyHasAnOwner() public {
        address legacyOwner = makeAddr("legacyOwner");
        stdstore.target(address(implementation)).sig(implementation.owner.selector).checked_write(legacyOwner);

        vm.expectRevert(bytes("already initialized"));
        implementation.init(identityRegistry, compliance, "Token", "TKN", 0, address(0));
    }

}
