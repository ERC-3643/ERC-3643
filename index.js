const path = require('path');

/**
 * Reads the Foundry artifact of `contractName`, compiled from `sourceName`, and returns it in the shape this
 * package has always exported (bytecode as hex strings, as in a Hardhat artifact).
 */
function artifact(sourceName, contractName) {
  const { abi, bytecode, deployedBytecode } = require(`./out/${path.basename(sourceName)}/${contractName}.json`);
  return {
    contractName,
    sourceName,
    abi,
    bytecode: bytecode.object,
    deployedBytecode: deployedBytecode.object,
    linkReferences: bytecode.linkReferences,
    deployedLinkReferences: deployedBytecode.linkReferences,
  };
}

// Token
const IToken = artifact('contracts/token/IToken.sol', 'IToken');
const Token = artifact('contracts/token/Token.sol', 'Token');
const TokenStorage = artifact('contracts/token/TokenStorage.sol', 'TokenStorage');
// Roles
const AgentRole = artifact('contracts/roles/AgentRole.sol', 'AgentRole');
const AgentRoleUpgradeable = artifact('contracts/roles/AgentRoleUpgradeable.sol', 'AgentRoleUpgradeable');
const Roles = artifact('contracts/roles/Roles.sol', 'Roles');
// registry
const IClaimTopicsRegistry = artifact('contracts/registry/interface/IClaimTopicsRegistry.sol', 'IClaimTopicsRegistry');
const ClaimTopicsRegistry = artifact('contracts/registry/implementation/ClaimTopicsRegistry.sol', 'ClaimTopicsRegistry');
const IIdentityRegistry = artifact('contracts/registry/interface/IIdentityRegistry.sol', 'IIdentityRegistry');
const IdentityRegistry = artifact('contracts/registry/implementation/IdentityRegistry.sol', 'IdentityRegistry');
const IIdentityRegistryStorage = artifact('contracts/registry/interface/IIdentityRegistryStorage.sol', 'IIdentityRegistryStorage');
const IdentityRegistryStorage = artifact('contracts/registry/implementation/IdentityRegistryStorage.sol', 'IdentityRegistryStorage');
const ITrustedIssuersRegistry = artifact('contracts/registry/interface/ITrustedIssuersRegistry.sol', 'ITrustedIssuersRegistry');
const TrustedIssuersRegistry = artifact('contracts/registry/implementation/TrustedIssuersRegistry.sol', 'TrustedIssuersRegistry');
// registry/Storage
const CTRStorage = artifact('contracts/registry/storage/CTRStorage.sol', 'CTRStorage');
const IRSStorage = artifact('contracts/registry/storage/IRSStorage.sol', 'IRSStorage');
const IRStorage = artifact('contracts/registry/storage/IRStorage.sol', 'IRStorage');
const TIRStorage = artifact('contracts/registry/storage/TIRStorage.sol', 'TIRStorage');
// proxy
const IProxy = artifact('contracts/proxy/interface/IProxy.sol', 'IProxy');
const AbstractProxy = artifact('contracts/proxy/AbstractProxy.sol', 'AbstractProxy');
const ClaimTopicsRegistryProxy = artifact('contracts/proxy/ClaimTopicsRegistryProxy.sol', 'ClaimTopicsRegistryProxy');
const IdentityRegistryProxy = artifact('contracts/proxy/IdentityRegistryProxy.sol', 'IdentityRegistryProxy');
const IdentityRegistryStorageProxy = artifact('contracts/proxy/IdentityRegistryStorageProxy.sol', 'IdentityRegistryStorageProxy');
const ModularComplianceProxy = artifact('contracts/proxy/ModularComplianceProxy.sol', 'ModularComplianceProxy');
const TokenProxy = artifact('contracts/proxy/TokenProxy.sol', 'TokenProxy');
const TrustedIssuersRegistryProxy = artifact('contracts/proxy/TrustedIssuersRegistryProxy.sol', 'TrustedIssuersRegistryProxy');
// proxy/authority
const IAFactory = artifact('contracts/proxy/authority/IAFactory.sol', 'IAFactory');
const IIAFactory = artifact('contracts/proxy/authority/IIAFactory.sol', 'IIAFactory');
const ITREXImplementationAuthority = artifact('contracts/proxy/authority/ITREXImplementationAuthority.sol', 'ITREXImplementationAuthority');
const TREXImplementationAuthority = artifact('contracts/proxy/authority/TREXImplementationAuthority.sol', 'TREXImplementationAuthority');
// factory
const ITREXFactory = artifact('contracts/factory/ITREXFactory.sol', 'ITREXFactory');
const TREXFactory = artifact('contracts/factory/TREXFactory.sol', 'TREXFactory');
// gateway
const ITREXGateway = artifact('contracts/factory/ITREXGateway.sol', 'ITREXGateway');
const TREXGateway = artifact('contracts/factory/TREXGateway.sol', 'TREXGateway');
// compliance
const IModularCompliance = artifact('contracts/compliance/modular/IModularCompliance.sol', 'IModularCompliance');
const MCStorage = artifact('contracts/compliance/modular/MCStorage.sol', 'MCStorage');
const ModularCompliance = artifact('contracts/compliance/modular/ModularCompliance.sol', 'ModularCompliance');
// compliance/modular/modules
const IModule = artifact('contracts/compliance/modular/modules/IModule.sol', 'IModule');
const AbstractModule = artifact('contracts/compliance/modular/modules/AbstractModule.sol', 'AbstractModule');
const AbstractModuleUpgradeable = artifact('contracts/compliance/modular/modules/AbstractModuleUpgradeable.sol', 'AbstractModuleUpgradeable');
const ModuleProxy = artifact('contracts/compliance/modular/modules/ModuleProxy.sol', 'ModuleProxy');
const TestModule = artifact('contracts/compliance/modular/modules/TestModule.sol', 'TestModule');

module.exports = {
  contracts: {
    // Token
    Token,
    TokenStorage,
    // Roles
    AgentRole,
    AgentRoleUpgradeable,
    Roles,
    // registry
    ClaimTopicsRegistry,
    IdentityRegistry,
    IdentityRegistryStorage,
    TrustedIssuersRegistry,
    // registry/Storage
    CTRStorage,
    IRSStorage,
    IRStorage,
    TIRStorage,
    // proxy
    AbstractProxy,
    ClaimTopicsRegistryProxy,
    IdentityRegistryProxy,
    IdentityRegistryStorageProxy,
    ModularComplianceProxy,
    TokenProxy,
    TrustedIssuersRegistryProxy,
    // proxy/authority
    TREXImplementationAuthority,
    // factory
    TREXFactory,
    // gateway
    TREXGateway,
    // compliance
    MCStorage,
    ModularCompliance,
    // compliance/modular/modules
    AbstractModule,
    AbstractModuleUpgradeable,
    ModuleProxy,
    TestModule,
  },
  interfaces: {
    IToken,
    IClaimTopicsRegistry,
    IIdentityRegistry,
    IIdentityRegistryStorage,
    ITrustedIssuersRegistry,
    IProxy,
    IAFactory,
    IIAFactory,
    ITREXImplementationAuthority,
    ITREXFactory,
    ITREXGateway,
    IModularCompliance,
    IModule,
  },
};
