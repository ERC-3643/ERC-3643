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

import { ClaimTopicsRegistryProxy } from "contracts/proxy/ClaimTopicsRegistryProxy.sol";
import { IdentityRegistryProxy } from "contracts/proxy/IdentityRegistryProxy.sol";
import { IdentityRegistryStorageProxy } from "contracts/proxy/IdentityRegistryStorageProxy.sol";
import { ModularComplianceProxy } from "contracts/proxy/ModularComplianceProxy.sol";
import { TokenProxy } from "contracts/proxy/TokenProxy.sol";
import { TrustedIssuersRegistryProxy } from "contracts/proxy/TrustedIssuersRegistryProxy.sol";
import { TREXImplementationAuthority } from "contracts/proxy/authority/TREXImplementationAuthority.sol";
import { IProxy } from "contracts/proxy/interface/IProxy.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { ImplementationWithoutInit } from "test/integration/mocks/ImplementationWithoutInit.sol";
import { SingleImplementationAuthority } from "test/integration/mocks/SingleImplementationAuthority.sol";

/// @title ProxiesTest
/// @notice Tests the checks in the constructors of the six T-REX proxies, and AbstractProxy.setImplementationAuthority.
/// @dev A T-REX proxy does not store its implementation: it stores an implementation authority and asks it for the
///  implementation on every call. Its constructor checks its arguments, stores the authority, then calls `init` on
///  the implementation. Starts from the suite of {TREXSuiteTest}, whose contracts sit behind such proxies.
contract ProxiesTest is TREXSuiteTest {

    /// @dev An authority whose implementation has no `init`: every proxy built on it fails to initialize.
    address internal brokenAuthority;

    function setUp() public override {
        super.setUp();
        brokenAuthority = address(new SingleImplementationAuthority(address(new ImplementationWithoutInit())));
    }

    // ----- Constructors: zero authority -----

    function test_constructors_RevertWhen_TheAuthorityIsTheZeroAddress() public {
        vm.expectRevert(bytes("invalid argument - zero address"));
        new ClaimTopicsRegistryProxy(address(0));

        vm.expectRevert(bytes("invalid argument - zero address"));
        new TrustedIssuersRegistryProxy(address(0));

        vm.expectRevert(bytes("invalid argument - zero address"));
        new IdentityRegistryStorageProxy(address(0));

        vm.expectRevert(bytes("invalid argument - zero address"));
        new ModularComplianceProxy(address(0));

        vm.expectRevert(bytes("invalid argument - zero address"));
        new IdentityRegistryProxy(address(0), anotherWallet, anotherWallet, anotherWallet);

        vm.expectRevert(bytes("invalid argument - zero address"));
        new TokenProxy(address(0), anotherWallet, anotherWallet, TOKEN_NAME, TOKEN_SYMBOL, TOKEN_DECIMALS, address(0));
    }

    // ----- Constructors: failed initialization -----

    function test_constructors_RevertWhen_TheImplementationCannotBeInitialized() public {
        vm.expectRevert(bytes("Initialization failed."));
        new ClaimTopicsRegistryProxy(brokenAuthority);

        vm.expectRevert(bytes("Initialization failed."));
        new TrustedIssuersRegistryProxy(brokenAuthority);

        vm.expectRevert(bytes("Initialization failed."));
        new IdentityRegistryStorageProxy(brokenAuthority);

        vm.expectRevert(bytes("Initialization failed."));
        new ModularComplianceProxy(brokenAuthority);

        vm.expectRevert(bytes("Initialization failed."));
        new IdentityRegistryProxy(brokenAuthority, anotherWallet, anotherWallet, anotherWallet);

        vm.expectRevert(bytes("Initialization failed."));
        new TokenProxy(
            brokenAuthority, anotherWallet, anotherWallet, TOKEN_NAME, TOKEN_SYMBOL, TOKEN_DECIMALS, address(0)
        );
    }

    // ----- TokenProxy arguments -----

    function test_tokenProxy_RevertWhen_TheNameIsEmpty() public {
        vm.expectRevert(bytes("invalid argument - empty string"));
        new TokenProxy(
            address(trexImplementationAuthority),
            address(identityRegistry),
            address(defaultCompliance),
            "",
            TOKEN_SYMBOL,
            TOKEN_DECIMALS,
            address(0)
        );
    }

    function test_tokenProxy_RevertWhen_DecimalsAreAboveEighteen() public {
        vm.expectRevert(bytes("decimals between 0 and 18"));
        new TokenProxy(
            address(trexImplementationAuthority),
            address(identityRegistry),
            address(defaultCompliance),
            TOKEN_NAME,
            TOKEN_SYMBOL,
            19,
            address(0)
        );
    }

    // ----- setImplementationAuthority -----

    function test_setImplementationAuthority_RevertWhen_SenderIsNotTheCurrentAuthority() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("only current implementationAuthority can call"));
        IProxy(address(token)).setImplementationAuthority(anotherWallet);
    }

    function test_setImplementationAuthority_RevertWhen_NewAuthorityIsTheZeroAddress() public {
        vm.prank(address(trexImplementationAuthority));
        vm.expectRevert(bytes("invalid argument - zero address"));
        IProxy(address(token)).setImplementationAuthority(address(0));
    }

    function test_setImplementationAuthority_RevertWhen_NewAuthorityHasNoImplementations() public {
        TREXImplementationAuthority emptyAuthority = new TREXImplementationAuthority(true, address(0), address(0));

        vm.prank(address(trexImplementationAuthority));
        vm.expectRevert(bytes("invalid Implementation Authority"));
        IProxy(address(token)).setImplementationAuthority(address(emptyAuthority));
    }

}
