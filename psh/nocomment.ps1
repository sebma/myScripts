function nocomment () {
	sls -NotMatch "^\s*(#|$|;|//)" @args | % Line
}
nocomment @args
