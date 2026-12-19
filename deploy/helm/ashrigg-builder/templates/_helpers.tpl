{{- define "ashrigg-builder.labels" -}}
app.kubernetes.io/name: ashrigg-builder
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/* The pod-level settings for the chosen pod security level. */}}
{{- define "ashrigg-builder.podSecurity" -}}
hostUsers: false
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  runAsGroup: 1000
  seccompProfile: {type: Localhost, localhostProfile: profiles/ashrigg-build.json}
  {{- if .Values.nodeProfiles.appArmor }}
  appArmorProfile: {type: Localhost, localhostProfile: ashrigg-build}
  {{- end }}
  {{- with .Values.nodeProfiles.seLinuxType }}
  seLinuxOptions: {type: {{ . }}}
  {{- end }}
{{- end }}

{{/* The build container's environment, shared by the Job and the
cluster check (`helm test`), so the check sees what a build would. */}}
{{- define "ashrigg-builder.buildEnv" -}}
- {name: HOME, value: /work/home}
{{- if .Values.registryAuth.secretName }}
- {name: DOCKER_CONFIG, value: /auth}
{{- end }}
{{- if and .Values.cluster.enabled (not .Values.cluster.allowUnconfinedSteps) }}
# A build step the pod can't confine is refused, not run beside the
# ServiceAccount's token.
- {name: ASHRIGG_REQUIRE_SANDBOX, value: "1"}
{{- end }}
{{- if and .Values.cluster.enabled .Values.cluster.licenseSecret }}
- {name: ASHRIGG_LICENSE, value: /license/{{ .Values.cluster.licenseKey }}}
{{- with .Values.cluster.licenseService }}
- {name: ASHRIGG_LICENSE_SERVICE, value: {{ . | quote }}}
{{- end }}
{{- end }}
{{- end }}

{{/* The build container's mounts: /work, the push credential, the licence. */}}
{{- define "ashrigg-builder.buildMounts" -}}
- {name: work, mountPath: /work}
{{- if .Values.registryAuth.secretName }}
- {name: auth, mountPath: /auth, readOnly: true}
{{- end }}
{{- if and .Values.cluster.enabled .Values.cluster.licenseSecret }}
- {name: license, mountPath: /license, readOnly: true}
{{- end }}
{{- end }}

{{/* The volumes behind buildMounts. */}}
{{- define "ashrigg-builder.buildVolumes" -}}
- {name: work, emptyDir: {}}
{{- if .Values.registryAuth.secretName }}
- name: auth
  secret:
    secretName: {{ .Values.registryAuth.secretName }}
    items: [{key: .dockerconfigjson, path: config.json}]
{{- end }}
{{- if and .Values.cluster.enabled .Values.cluster.licenseSecret }}
- name: license
  secret:
    secretName: {{ .Values.cluster.licenseSecret }}
    items: [{key: {{ .Values.cluster.licenseKey }}, path: {{ .Values.cluster.licenseKey }}}]
{{- end }}
{{- end }}

{{/* The container-level settings. */}}
{{- define "ashrigg-builder.containerSecurity" -}}
allowPrivilegeEscalation: false
capabilities: {drop: [ALL]}
procMount: {{ if eq .Values.podSecurity "baseline" }}Unmasked{{ else }}Default{{ end }}
{{- end }}
