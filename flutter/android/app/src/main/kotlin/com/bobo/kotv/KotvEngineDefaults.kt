package com.bobo.kotv

/** 本机 Go 引擎默认端口 / 根地址（与 Flutter kotvDefaultEnginePort、Go localproxy.DefaultPort 一致）。
 *  19978 刻意避开 FongMi 的 9978–9998 扫描区间，两者同机同开不再抢端口。 */
object KotvEngineDefaults {
  const val PORT = 19978
  const val BASE_URL = "http://127.0.0.1:$PORT"

  /** 引擎因端口被别的程序占着而退出的退出码（与 Go localproxy.ExitPortInUse、Flutter kotvEnginePortInUseExit 同值）。 */
  const val EXIT_PORT_IN_USE = 98
}
