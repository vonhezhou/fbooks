/// 分享来源每次会生成新的临时路径，使用内容身份关联重复分享的同一份出版物。
abstract interface class SharedPublicationIdentity {
  Future<Uri?> identify(Uri location);
}
