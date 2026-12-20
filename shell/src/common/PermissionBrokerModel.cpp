// LunaOS Permission Broker UI Model
// SPDX-License-Identifier: GPL-3.0-only

#include "PermissionBrokerModel.h"

#include <QDateTime>
#include <QVariantMap>

PermissionBrokerModel::PermissionBrokerModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_grants = {
        { QStringLiteral("g-01"), QStringLiteral("Video Call"), QStringLiteral("org.lunaos.videocall"),
          QStringLiteral("LunaOS Project"), true, QStringLiteral("sha256:4a91…c1e7"),
          QStringLiteral("microvm"), QStringLiteral("Microphone (Built-in Array)"),
          QStringLiteral("microphone"), QStringLiteral("ThisSession"), QStringLiteral("Active"), true, 4182 },
        { QStringLiteral("g-02"), QStringLiteral("Video Call"), QStringLiteral("org.lunaos.videocall"),
          QStringLiteral("LunaOS Project"), true, QStringLiteral("sha256:4a91…c1e7"),
          QStringLiteral("microvm"), QStringLiteral("Screen Share (Display 1)"),
          QStringLiteral("screen"), QStringLiteral("ThisSession"), QStringLiteral("Active"), true, 4182 },
        { QStringLiteral("g-03"), QStringLiteral("Field Notes"), QStringLiteral("org.lunaos.notes"),
          QStringLiteral("LunaOS Project"), true, QStringLiteral("sha256:8d02…7b40"),
          QStringLiteral("standard"), QStringLiteral("Proxied File: /Documents/roadmap.md"),
          QStringLiteral("file"), QStringLiteral("ThisSession"), QStringLiteral("Active"), false, 3890 },
        { QStringLiteral("g-04"), QStringLiteral("Keyring Viewer"), QStringLiteral("org.lunaos.keyring"),
          QStringLiteral("Community Build"), false, QStringLiteral("sha256:c7f5…09aa"),
          QStringLiteral("standard"), QStringLiteral("Clipboard Read (single paste)"),
          QStringLiteral("clipboard"), QStringLiteral("Once"), QStringLiteral("Active"), false, 5104 },
        { QStringLiteral("g-05"), QStringLiteral("Weather Desk"), QStringLiteral("org.example.weather"),
          QStringLiteral("Unsigned Local App"), false, QStringLiteral("sha256:1b19…5e03"),
          QStringLiteral("standard"), QStringLiteral("Camera (Integrated HD)"),
          QStringLiteral("camera"), QStringLiteral("Once"), QStringLiteral("Revoked"), false, 5412 },
    };

    m_egressRules = {
        QVariantMap{ { "app", "org.lunaos.videocall" }, { "endpoint", "TCP 443 · turn.lunaos.example" },
                     { "pin", "IP-pinned public address" }, { "allowed", true } },
        QVariantMap{ { "app", "org.lunaos.notes" }, { "endpoint", "network_mode = none" },
                     { "pin", "No route / no DNS" }, { "allowed", false } },
        QVariantMap{ { "app", "org.example.weather" }, { "endpoint", "TCP 80 · 169.254.169.254" },
                     { "pin", "NonPublicAddress blocked" }, { "allowed", false } },
    };

    m_sandboxes = {
        QVariantMap{ { "name", "Video Call" }, { "appId", "org.lunaos.videocall" }, { "tier", "microvm" },
                     { "domain", "lunaos_app_t" }, { "seccomp", "strict-desktop-v1" },
                     { "landlock", "ABI 5" }, { "mem", "318 / 512 MiB" }, { "memRatio", 0.62 }, { "net", "brokered" } },
        QVariantMap{ { "name", "Field Notes" }, { "appId", "org.lunaos.notes" }, { "tier", "standard" },
                     { "domain", "lunaos_app_t" }, { "seccomp", "strict-desktop-v1" },
                     { "landlock", "ABI 5" }, { "mem", "108 / 512 MiB" }, { "memRatio", 0.21 }, { "net", "none" } },
        QVariantMap{ { "name", "Keyring Viewer" }, { "appId", "org.lunaos.keyring" }, { "tier", "standard" },
                     { "domain", "lunaos_app_t" }, { "seccomp", "strict-desktop-v1" },
                     { "landlock", "ABI 5" }, { "mem", "72 / 512 MiB" }, { "memRatio", 0.14 }, { "net", "none" } },
    };

    appendAudit(QStringLiteral("policy_compiled"), QStringLiteral("accent"),
                QStringLiteral("strict-desktop-v1 · unknown syscall => KILL_PROCESS · Landlock ABI 5"));
    appendAudit(QStringLiteral("portal_capture_active"), QStringLiteral("warn"),
                QStringLiteral("org.lunaos.videocall · microphone + screen share · indicator visible"));
    appendAudit(QStringLiteral("egress_decision"), QStringLiteral("danger"),
                QStringLiteral("169.254.169.254:80 denied (NonPublicAddress)"));
}

int PermissionBrokerModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : static_cast<int>(m_grants.size());
}

QVariant PermissionBrokerModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_grants.size()) {
        return {};
    }
    const auto &g = m_grants.at(index.row());
    switch (role) {
    case IdRole: return g.id;
    case AppNameRole: return g.appName;
    case AppIdRole: return g.appId;
    case PublisherRole: return g.publisher;
    case VerifiedRole: return g.verified;
    case DigestRole: return g.digest;
    case TierRole: return g.tier;
    case ResourceRole: return g.resource;
    case ResourceKindRole: return g.resourceKind;
    case ScopeRole: return g.scope;
    case StatusRole: return g.status;
    case CapturingRole: return g.capturing;
    case PidRole: return g.pid;
    default: return {};
    }
}

QHash<int, QByteArray> PermissionBrokerModel::roleNames() const
{
    return {
        { IdRole, "grantId" },
        { AppNameRole, "appName" },
        { AppIdRole, "appId" },
        { PublisherRole, "publisher" },
        { VerifiedRole, "verified" },
        { DigestRole, "digest" },
        { TierRole, "tier" },
        { ResourceRole, "resource" },
        { ResourceKindRole, "resourceKind" },
        { ScopeRole, "scope" },
        { StatusRole, "status" },
        { CapturingRole, "capturing" },
        { PidRole, "pid" },
    };
}

int PermissionBrokerModel::activeGrantCount() const
{
    int count = 0;
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active")) {
            ++count;
        }
    }
    return count;
}

int PermissionBrokerModel::activeCaptureCount() const
{
    int count = 0;
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active") && g.capturing) {
            ++count;
        }
    }
    return count;
}

bool PermissionBrokerModel::hasActiveCapture(const QString &kind) const
{
    for (const auto &g : m_grants) {
        if (g.status == QStringLiteral("Active") && g.capturing && g.resourceKind == kind) {
            return true;
        }
    }
    return false;
}

bool PermissionBrokerModel::micActive() const { return hasActiveCapture(QStringLiteral("microphone")); }
bool PermissionBrokerModel::cameraActive() const { return hasActiveCapture(QStringLiteral("camera")); }
bool PermissionBrokerModel::screenActive() const { return hasActiveCapture(QStringLiteral("screen")); }

void PermissionBrokerModel::revokeGrant(const QString &grantId)
{
    for (int i = 0; i < m_grants.size(); ++i) {
        auto &g = m_grants[i];
        if (g.id == grantId && g.status == QStringLiteral("Active")) {
            g.status = QStringLiteral("Revoked");
            g.capturing = false;
            const QModelIndex idx = index(i, 0);
            emit dataChanged(idx, idx, { StatusRole, CapturingRole });
            appendAudit(QStringLiteral("portal_grant_revoked"), QStringLiteral("danger"),
                        g.appId + QStringLiteral(" · ") + g.resource + QStringLiteral(" · channel closed"));
            emit summaryChanged();
            return;
        }
    }
}

void PermissionBrokerModel::stopCaptureKind(const QString &kind)
{
    bool changed = false;
    for (int i = 0; i < m_grants.size(); ++i) {
        auto &g = m_grants[i];
        if (g.status == QStringLiteral("Active") && g.capturing && g.resourceKind == kind) {
            g.status = QStringLiteral("Revoked");
            g.capturing = false;
            const QModelIndex idx = index(i, 0);
            emit dataChanged(idx, idx, { StatusRole, CapturingRole });
            appendAudit(QStringLiteral("portal_grant_revoked"), QStringLiteral("danger"),
                        g.appId + QStringLiteral(" · ") + kind + QStringLiteral(" stopped from menu bar"));
            changed = true;
        }
    }
    if (changed) {
        emit summaryChanged();
    }
}

void PermissionBrokerModel::recordPromptDecision(const QString &appId,
                                                 const QString &resource,
                                                 const QString &scope,
                                                 bool allowed)
{
    if (!allowed) {
        appendAudit(QStringLiteral("portal_grant_denied"), QStringLiteral("warn"),
                    appId + QStringLiteral(" · ") + resource + QStringLiteral(" denied by user"));
        return;
    }

    const QString id = QStringLiteral("g-%1").arg(QDateTime::currentMSecsSinceEpoch());
    beginInsertRows(QModelIndex(), 0, 0);
    m_grants.prepend({
        id, QStringLiteral("Video Call"), appId, QStringLiteral("LunaOS Project"), true,
        QStringLiteral("sha256:4a91…c1e7"), QStringLiteral("microvm"), resource,
        QStringLiteral("camera"), scope, QStringLiteral("Active"), true, 4182
    });
    endInsertRows();
    appendAudit(QStringLiteral("portal_grant_issued"), QStringLiteral("ok"),
                appId + QStringLiteral(" · ") + resource + QStringLiteral(" · scope=") + scope);
    emit summaryChanged();
}

void PermissionBrokerModel::appendAudit(const QString &event, const QString &tone, const QString &detail)
{
    m_auditEvents.prepend(QVariantMap{
        { "time", QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss")) },
        { "event", event },
        { "tone", tone },
        { "detail", detail },
    });
    while (m_auditEvents.size() > 30) {
        m_auditEvents.removeLast();
    }
    emit auditChanged();
}
