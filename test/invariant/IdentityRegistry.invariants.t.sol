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
import { IIdentity } from "@onchain-id/solidity/contracts/interface/IIdentity.sol";

import { IdentityRegistryProxy } from "contracts/proxy/IdentityRegistryProxy.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { IdentityRegistryHandler } from "test/invariant/handlers/IdentityRegistryHandler.sol";

/// @title IdentityRegistry invariants
/// @notice Stateful fuzzing of two identity registries bound to the suite's identity registry storage, the way two
///         tokens of one issuer share their investors. Writes go through either registry; reads must agree across
///         both and with the storage, for six wallets and three identities.
///
/// Invariants:
///   INV-1  both registries and the storage return the identity and the country last written, by either registry
///   INV-2  contains(wallet) holds exactly when an identity is stored, in both registries
///   INV-3  an unregistered wallet is never verified, and keeps no country
///   INV-4  the storage stays bound to both registries, each of them its agent
contract IdentityRegistryInvariants is StdInvariant, TREXSuiteTest {

    IdentityRegistryHandler internal handler;
    IdentityRegistry internal secondRegistry;

    function setUp() public override {
        super.setUp();

        vm.startPrank(deployer);
        secondRegistry = IdentityRegistry(
            address(
                new IdentityRegistryProxy(
                    address(trexImplementationAuthority),
                    address(trustedIssuersRegistry),
                    address(claimTopicsRegistry),
                    address(identityRegistryStorage)
                )
            )
        );
        identityRegistryStorage.bindIdentityRegistry(address(secondRegistry));
        secondRegistry.addAgent(tokenAgent);
        vm.stopPrank();

        IdentityRegistry[] memory registries = new IdentityRegistry[](2);
        registries[0] = identityRegistry;
        registries[1] = secondRegistry;
        address[] memory wallets = new address[](6);
        wallets[0] = aliceWallet;
        wallets[1] = bobWallet;
        wallets[2] = charlieWallet;
        for (uint256 i = 3; i < wallets.length; ++i) {
            wallets[i] = makeAddr(string.concat("wallet", vm.toString(i)));
        }
        IIdentity[] memory identities = new IIdentity[](3);
        identities[0] = aliceIdentity;
        identities[1] = bobIdentity;
        identities[2] = charlieIdentity;
        handler = new IdentityRegistryHandler(tokenAgent, registries, wallets, identities);

        targetContract(address(handler));
        bytes4[] memory selectors = new bytes4[](4);
        selectors[0] = IdentityRegistryHandler.registerIdentity.selector;
        selectors[1] = IdentityRegistryHandler.updateIdentity.selector;
        selectors[2] = IdentityRegistryHandler.updateCountry.selector;
        selectors[3] = IdentityRegistryHandler.deleteIdentity.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

    /// INV-1
    function invariant_everyReadReturnsTheLastWrite() public view {
        for (uint256 w = 0; w < handler.walletCount(); ++w) {
            address wallet = handler.walletAt(w);
            address expectedIdentity = address(handler.ghostIdentity(wallet));
            uint16 expectedCountry = handler.ghostCountry(wallet);
            assertEq(address(identityRegistryStorage.storedIdentity(wallet)), expectedIdentity, "INV-1 stored id");
            assertEq(identityRegistryStorage.storedInvestorCountry(wallet), expectedCountry, "INV-1 stored country");
            for (uint256 r = 0; r < handler.registryCount(); ++r) {
                IdentityRegistry registry = handler.registryAt(r);
                assertEq(address(registry.identity(wallet)), expectedIdentity, "INV-1 identity");
                assertEq(registry.investorCountry(wallet), expectedCountry, "INV-1 country");
            }
        }
    }

    /// INV-2
    function invariant_containsMeansAnIdentityIsStored() public view {
        for (uint256 w = 0; w < handler.walletCount(); ++w) {
            address wallet = handler.walletAt(w);
            bool stored = address(identityRegistryStorage.storedIdentity(wallet)) != address(0);
            for (uint256 r = 0; r < handler.registryCount(); ++r) {
                assertEq(handler.registryAt(r).contains(wallet), stored, "INV-2 contains disagrees with the storage");
            }
        }
    }

    /// INV-3
    function invariant_unregisteredWalletsAreNeverVerified() public view {
        for (uint256 w = 0; w < handler.walletCount(); ++w) {
            address wallet = handler.walletAt(w);
            if (identityRegistry.contains(wallet)) continue;
            assertEq(identityRegistry.investorCountry(wallet), 0, "INV-3 an unregistered wallet keeps a country");
            for (uint256 r = 0; r < handler.registryCount(); ++r) {
                assertFalse(handler.registryAt(r).isVerified(wallet), "INV-3 an unregistered wallet is verified");
            }
        }
    }

    /// INV-4
    function invariant_storageStaysBoundToBothRegistries() public view {
        address[] memory linked = identityRegistryStorage.linkedIdentityRegistries();
        assertEq(linked.length, 2, "INV-4 bound registries");
        assertEq(linked[0], address(identityRegistry), "INV-4 first registry");
        assertEq(linked[1], address(secondRegistry), "INV-4 second registry");
        assertTrue(identityRegistryStorage.isAgent(address(identityRegistry)), "INV-4 first registry agent");
        assertTrue(identityRegistryStorage.isAgent(address(secondRegistry)), "INV-4 second registry agent");
    }

    function invariant_callSummary() public view {
        console.log("registerIdentity ", handler.callsRegister());
        console.log("updateIdentity   ", handler.callsUpdateIdentity());
        console.log("updateCountry    ", handler.callsUpdateCountry());
        console.log("deleteIdentity   ", handler.callsDelete());
        console.log("successful writes", handler.successfulWrites());
    }

}
