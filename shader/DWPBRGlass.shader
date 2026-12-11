// ============================================================================
// DWPBRGlass · 玻璃（窗、镜片、瓶、透明外壳）
// GrabPass 折射 + 厚度吸收 + 菲涅尔反射，双面渲染
// ============================================================================
Shader "DWPBRGlass"
{
    Properties
    {
        _MainTex ("玻璃贴图 RGB / A", 2D) = "white" {}
        _Color ("玻璃染色", Color) = (1,1,1,1)
        _BumpMap ("法线贴图（磨砂/花纹）", 2D) = "bump" {}
        _BumpScale ("法线强度", Range(0,3)) = 1

        _Alpha ("整体不透明度", Range(0,1)) = 1
        _RefractStrength ("折射强度", Range(0,3)) = 0.5
        _IOR ("折射率 IOR", Range(1,2.5)) = 1.5
        _Thickness ("厚度", Range(0,1)) = 0.15
        _AbsorptionColor ("吸收颜色", Color) = (0.85,0.95,0.95,1)
        _AbsorptionDensity ("吸收密度", Range(0,20)) = 1.2
        _Fuzz ("磨砂程度", Range(0,3)) = 0

        _Smoothness ("光滑度", Range(0,1)) = 0.9
        _SpecTint ("高光染色", Color) = (1,1,1,1)
        _Reflectivity ("基础反射率 F0", Range(0,0.2)) = 0.04
        _SpecIntensity ("高光强度", Range(0,3)) = 1
        _SpecBoost ("高光增益", Range(0,4)) = 1

        _ReflectionTint ("反射染色", Color) = (1,1,1,1)
        _EnvCube ("环境反射 Cube", Cube) = "" {}
        _EnvSkyColor ("假天空：上方颜色", Color) = (0.45,0.5,0.62,1)
        _EnvGroundColor ("假天空：下方颜色", Color) = (0.1,0.1,0.12,1)
        _EnvSkyStrength ("假天空强度", Range(0,3)) = 0.5
        _EnvWeight ("环境 Cube 权重", Range(0,1)) = 0
        _EnvIntensity ("环境反射强度", Range(0,4)) = 1
        _MatCap ("MatCap 假反射", 2D) = "black" {}
        _MatCapStrength ("MatCap 强度", Range(0,2)) = 0

        _ShadowStrength ("阴影强度", Range(0,1)) = 1
        _CullMode ("剔除 (0关/1正/2背)", Range(0,2)) = 0
    }

    SubShader
    {
        // Transparent-100：GrabPass 要先于普通透明物画，抓到的背景才是干净的
        Tags { "Queue"="Transparent-100" "RenderType"="Transparent" "IgnoreProjector"="True" }
        LOD 300

        GrabPass { "_DWPBRBackground" }

        Pass
        {
            Name "FORWARD"
            Tags { "LightMode"="ForwardBase" }
            Cull [_CullMode]
            ZWrite Off
            ZTest LEqual
            Blend Off

            CGPROGRAM
            #pragma vertex dwVert
            #pragma fragment dwFragGlass
            #pragma target 3.0
            #pragma multi_compile_fwdbase
            #include "DWPBRGlassBody.cginc"
            ENDCG
        }
    }
    Fallback Off
}
