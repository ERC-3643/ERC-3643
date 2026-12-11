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
import { ITREXFactory } from "contracts/factory/ITREXFactory.sol";
import { IdentityRegistry } from "contracts/registry/implementation/IdentityRegistry.sol";
import { IdentityRegistryStorage } from "contracts/registry/implementation/IdentityRegistryStorage.sol";
import { Token } from "contracts/token/Token.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

/// @title TREXFactory property fuzzing
/// @notice Whatever the salt and the agents, a deployment yields one complete suite, wired together, owned by the
///         token owner, and recorded under its salt.
contract TREXFactoryFuzzTest is TREXSuiteTest {

    uint256 internal constant MAX_AGENTS = 5;

    // ----- deployTREXSuite -----

    function testFuzz_deployTREXSuite_DeploysAWiredSuiteUnderTheSalt(string memory _salt) public {
        vm.assume(bytes(_salt).length > 0);

        Token deployedToken = _deploy(_salt, _tokenDetails(deployer, "Token name", "SYM"));

        IdentityRegistry registry = IdentityRegistry(address(deployedToken.identityRegistry()));
        IdentityRegistryStorage registryStorage = IdentityRegistryStorage(address(registry.identityStorage()));
        ModularCompliance compliance = ModularCompliance(address(deployedToken.compliance()));
        assertEq(deployedToken.owner(), deployer, "token owner");
        assertEq(registry.owner(), deployer, "identity registry owner");
        assertEq(compliance.owner(), deployer, "compliance owner");
        assertEq(compliance.getTokenBound(), address(deployedToken), "compliance bound to the token");
        assertTrue(registry.isAgent(address(deployedToken)), "the token is agent of its identity registry");
        assertEq(registryStorage.linkedIdentityRegistries()[0], address(registry), "registry bound to its storage");
        assertTrue(deployedToken.onchainID() != address(0), "the token received an ONCHAINID");
        assertTrue(deployedToken.paused(), "a new token starts paused");
    }

    function testFuzz_deployTREXSuite_RevertWhen_TheSaltWasAlreadyUsed(string memory _salt) public {
        vm.assume(bytes(_salt).length > 0);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        vm.startPrank(deployer);
        trexFactory.deployTREXSuite(_salt, tokenDetails, claimDetails);

        vm.expectRevert(bytes("token already deployed"));
        trexFactory.deployTREXSuite(_salt, tokenDetails, claimDetails);
        vm.stopPrank();
    }

    function testFuzz_deployTREXSuite_GivesDistinctSaltsDistinctSuites(string memory _saltA, string memory _saltB)
        public
    {
        vm.assume(bytes(_saltA).length > 0 && bytes(_saltB).length > 0);
        vm.assume(keccak256(bytes(_saltA)) != keccak256(bytes(_saltB)));

        Token tokenA = _deploy(_saltA, _tokenDetails(deployer, "Token A", "TKA"));
        Token tokenB = _deploy(_saltB, _tokenDetails(deployer, "Token B", "TKB"));

        assertTrue(address(tokenA) != address(tokenB), "distinct tokens");
        assertTrue(address(tokenA.identityRegistry()) != address(tokenB.identityRegistry()), "distinct registries");
        assertTrue(address(tokenA.compliance()) != address(tokenB.compliance()), "distinct compliances");
    }

    function testFuzz_deployTREXSuite_AddsEveryConfiguredAgent(uint256 _irAgentCount, uint256 _tokenAgentCount) public {
        _irAgentCount = bound(_irAgentCount, 0, MAX_AGENTS);
        _tokenAgentCount = bound(_tokenAgentCount, 0, MAX_AGENTS);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        tokenDetails.irAgents = _agents("irAgent", _irAgentCount);
        tokenDetails.tokenAgents = _agents("tokenAgent", _tokenAgentCount);

        Token deployedToken = _deploy("salt", tokenDetails);

        IdentityRegistry registry = IdentityRegistry(address(deployedToken.identityRegistry()));
        for (uint256 i = 0; i < _irAgentCount; ++i) {
            assertTrue(registry.isAgent(tokenDetails.irAgents[i]), "identity registry agent");
        }
        for (uint256 i = 0; i < _tokenAgentCount; ++i) {
            assertTrue(deployedToken.isAgent(tokenDetails.tokenAgents[i]), "token agent");
        }
    }

    function testFuzz_deployTREXSuite_RevertWhen_MoreThanFiveAgentsOfOneKind(uint256 _count, bool _onTheToken) public {
        _count = bound(_count, MAX_AGENTS + 1, 20);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        if (_onTheToken) {
            tokenDetails.tokenAgents = _agents("tokenAgent", _count);
        } else {
            tokenDetails.irAgents = _agents("irAgent", _count);
        }
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();

        vm.prank(deployer);
        vm.expectRevert(bytes("max 5 agents at deployment"));
        trexFactory.deployTREXSuite("salt", tokenDetails, claimDetails);
    }

    function testFuzz_deployTREXSuite_RevertWhen_MoreThanFiveClaimTopicsOrIssuers(uint256 _count, bool _topics) public {
        _count = bound(_count, 6, 20);
        ITREXFactory.TokenDetails memory tokenDetails = _tokenDetails(deployer, "Token name", "SYM");
        ITREXFactory.ClaimDetails memory claimDetails = _noClaims();
        bytes memory expectedReason;
        if (_topics) {
            claimDetails.claimTopics = new uint256[](_count);
            expectedReason = "max 5 claim topics at deployment";
        } else {
            claimDetails.issuers = new address[](_count);
            claimDetails.issuerClaims = new uint256[][](_count);
            expectedReason = "max 5 claim issuers at deployment";
        }

        vm.prank(deployer);
        vm.expectRevert(expectedReason);
        trexFactory.deployTREXSuite("salt", tokenDetails, claimDetails);
    }

    // ----- Helpers -----

    function _deploy(string memory _salt, ITREXFactory.TokenDetails memory _details)
        private
        returns (Token deployedToken)
    {
        vm.prank(deployer);
        trexFactory.deployTREXSuite(_salt, _details, _noClaims());
        deployedToken = Token(trexFactory.getToken(_salt));
    }

    /// @dev `_count` distinct labelled addresses.
    function _agents(string memory _label, uint256 _count) private returns (address[] memory agents) {
        agents = new address[](_count);
        for (uint256 i = 0; i < _count; ++i) {
            agents[i] = makeAddr(string.concat(_label, vm.toString(i)));
        }
    }

}
