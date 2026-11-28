#include <QCoreApplication>
#include <QDebug>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSslSocket>
#include <QTimer>
#include <QUrl>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QNetworkAccessManager manager;
    qInfo() << "Qt:" << qVersion();
    qInfo() << "Plugin paths:" << app.libraryPaths();
    qInfo() << "TLS backends:" << QSslSocket::availableBackends();
    qInfo() << "Active backend:" << QSslSocket::activeBackend();
    qInfo() << "SSL supported:" << QSslSocket::supportsSsl();
    qInfo() << "OpenSSL build:" << QSslSocket::sslLibraryBuildVersionString();
    qInfo() << "OpenSSL runtime:" << QSslSocket::sslLibraryVersionString();
    qInfo() << "Supported schemes:" << manager.supportedSchemes();
    if (!QSslSocket::supportsSsl() || !manager.supportedSchemes().contains("https"))
        return 1;
    if (app.arguments().size() < 2)
        return 0;
    const QUrl url(app.arguments().at(1));
    if (!url.isValid() || url.scheme() != "https") {
        qCritical() << "Optional argument must be an https:// URL";
        return 2;
    }
    auto *reply = manager.get(QNetworkRequest(url));
    QObject::connect(reply, &QNetworkReply::finished, &app, [reply, &app]() {
        qInfo() << "HTTP status:" << reply->attribute(QNetworkRequest::HttpStatusCodeAttribute);
        qInfo() << "Result:" << reply->errorString();
        const int result = reply->error() == QNetworkReply::NoError ? 0 : 1;
        reply->deleteLater();
        app.exit(result);
    });
    QTimer::singleShot(20000, &app, [&app]() {
        qCritical() << "HTTPS check timed out after 20 seconds";
        app.exit(3);
    });
    return app.exec();
}
